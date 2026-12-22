"""Train and validate an offline open-set muzzle verifier.

The matcher uses SIFT texture descriptors and RANSAC geometry. Logistic
regression learns whether the resulting correspondence evidence is genuine.
New identities are enrolled with photographs and never require retraining.
"""
import json
import hashlib
import math
import os
import random
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / 'datasets' / 'raw'
ASSETS = ROOT / 'app' / 'assets'
OUTPUT = Path(os.environ.get('AAVIN_MODEL_OUTPUT', str(ASSETS)))
RNG = random.Random(213)
cv2.setNumThreads(1)


def extract(path):
    image = cv2.imread(str(path), cv2.IMREAD_GRAYSCALE)
    if image is None:
        return None
    h, w = image.shape
    scale = 480 / max(h, w)
    image = cv2.resize(image, (round(w * scale), round(h * scale)))
    image = cv2.createCLAHE(2.0, (8, 8)).apply(image)
    keypoints, descriptors = cv2.SIFT_create(nfeatures=700, contrastThreshold=.025).detectAndCompute(image, None)
    if descriptors is None or len(keypoints) < 4:
        return None
    return (np.array([k.pt for k in keypoints]), descriptors, image.shape)


def evidence(query, reference):
    if query is None or reference is None:
        return np.zeros(4), 0
    pairs = cv2.BFMatcher(cv2.NORM_L2).knnMatch(query[1], reference[1], k=2)
    good = [pair[0] for pair in pairs if len(pair) == 2 and pair[0].distance < .77 * pair[1].distance]
    if len(good) < 4:
        return np.array([0, math.log1p(len(good)), 0, 0]), 0
    src = np.float32([query[0][m.queryIdx] for m in good])
    dst = np.float32([reference[0][m.trainIdx] for m in good])
    _, mask = cv2.findHomography(src, dst, cv2.RANSAC, 5, maxIters=600)
    if mask is None:
        return np.array([0, math.log1p(len(good)), 0, 0]), 0
    inliers = int(mask.sum())
    points = src[mask.ravel() != 0]
    area = cv2.contourArea(cv2.convexHull(points)) / (query[2][0] * query[2][1]) if len(points) >= 3 else 0
    return np.array([math.log1p(inliers), math.log1p(len(good)), inliers / len(good), area]), inliers


def groups(directory):
    output = defaultdict(list)
    for path in sorted(directory.rglob('*')):
        if path.suffix.lower() in {'.jpg', '.jpeg', '.png'} and not path.name.startswith('.'):
            output[path.parent.name].append(path)
    return {key: files for key, files in output.items() if len(files) >= 3 and key != 'perturbed'}


def pair_examples(animals, features, maximum=10):
    selected = []
    identities = sorted(animals)
    for identity in identities:
        files = animals[identity]
        for _ in range(min(maximum, len(files) * 2)):
            a, b = RNG.sample(files, 2)
            other = RNG.choice([i for i in identities if i != identity])
            c = RNG.choice(animals[other])
            selected.extend([(a, b, 1), (a, c, 0)])
    def row(pair):
        a, b, label = pair
        return evidence(features[a], features[b])[0], label
    with ThreadPoolExecutor(max_workers=8) as pool:
        values = list(pool.map(row, selected))
    return np.stack([v[0] for v in values]), np.array([v[1] for v in values])


def sigmoid(x):
    return 1 / (1 + np.exp(-np.clip(x, -30, 30)))


def main():
    source = RAW / 'muzzle268' if (RAW / 'muzzle268').exists() else RAW / 'muzzle268-resized' / 'web'
    animals = groups(source)
    print(f'Training source: {source}, {len(animals)} identities', flush=True)
    if len(animals) < 20:
        raise RuntimeError('At least 20 independent training identities are required')
    identities = sorted(animals)
    RNG.shuffle(identities)
    cutoff = int(len(identities) * .8)
    train = {key: animals[key] for key in identities[:cutoff]}
    validation = {key: animals[key] for key in identities[cutoff:]}
    for group in (train, validation):
        for key, files in group.items():
            group[key] = RNG.sample(files, min(10, len(files)))
    all_files = list({p for group in (train, validation) for files in group.values() for p in files})
    with ThreadPoolExecutor(max_workers=8) as pool:
        features = dict(zip(all_files, pool.map(extract, all_files)))
    x, y = pair_examples(train, features)
    v, vy = pair_examples(validation, features)
    mean, std = x.mean(axis=0), np.maximum(x.std(axis=0), .001)
    z = (x - mean) / std
    w, bias = np.zeros(z.shape[1]), 0.
    for _ in range(1500):
        error = sigmoid(z @ w + bias) - y
        w -= .08 * ((z.T @ error) / len(y) + .005 * w)
        bias -= .08 * error.mean()
    probabilities = sigmoid(((v - mean) / std) @ w + bias)
    threshold = max(.70, min(.99, float(np.quantile(probabilities[vy == 0], .995)) + .02))
    model = {'version': 'sift-logistic-1', 'mean': mean.tolist(), 'std': std.tolist(), 'weights': w.tolist(), 'bias': float(bias), 'threshold': threshold,
             'trainingIdentities': len(train), 'validationIdentities': len(validation), 'trainingPairs': len(y), 'validationPairs': len(vy), 'source': str(source.relative_to(ROOT))}
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / 'recognition.json').write_text(json.dumps(model, indent=2))
    print('Model:', model, flush=True)
    print('Validation true accept:', float(np.mean(probabilities[vy == 1] >= threshold)), 'false accept:', float(np.mean(probabilities[vy == 0] >= threshold)), flush=True)

    refs = sorted((RAW / 'mcnd-train' / 'train').rglob('*.jpg'))
    published_queries = sorted((RAW / 'mcnd-test' / 'test').rglob('*.jpg'))
    reference_hashes = {hashlib.sha256(path.read_bytes()).digest() for path in refs}
    queries = [path for path in published_queries
               if hashlib.sha256(path.read_bytes()).digest() not in reference_hashes]
    with ThreadPoolExecutor(max_workers=8) as pool:
        reference_features = list(zip(refs, pool.map(extract, refs)))
        query_features = list(zip(queries, pool.map(extract, queries)))

    def rank(item):
        path, query = item
        results = defaultdict(lambda: (0, 0.0))
        for ref_path, reference in reference_features:
            e, count = evidence(query, reference)
            probability = float(sigmoid(((e - mean) / std) @ w + bias))
            identity = ref_path.parent.name
            if (count, probability) > results[identity]:
                results[identity] = (count, probability)
        return path.parent.name, results

    def decision(results):
        ranked = sorted(results.items(), key=lambda value: value[1], reverse=True)
        identity, (count, probability) = ranked[0]
        second = ranked[1][1][0] if len(ranked) > 1 else 0
        accepted = count >= 14 and count >= second + 6 and count >= 1.65 * second and probability >= threshold
        return identity, accepted

    with ThreadPoolExecutor(max_workers=8) as pool:
        results = list(pool.map(rank, query_features))
    ranking_correct = sum(decision(rows)[0] == identity for identity, rows in results)
    accepted_correct = sum(decision(rows) == (identity, True) for identity, rows in results)
    wrong_accepts = sum(decision(rows)[1] and decision(rows)[0] != identity for identity, rows in results)
    unknown_accepts = sum(decision({key: value for key, value in rows.items() if key != identity})[1] for identity, rows in results)
    report = {'testSource': 'Muzzle Cow New Dataset (Zenodo 7988559), official test folder', 'referenceImages': len(refs), 'testImages': len(queries), 'excludedExactDuplicates': len(published_queries) - len(queries), 'top1Correct': ranking_correct, 'acceptedCorrect': accepted_correct, 'wrongAccepts': wrong_accepts, 'rejectedKnown': len(queries) - accepted_correct - wrong_accepts, 'unknownTrials': len(queries), 'unknownFalseAccepts': unknown_accepts}
    (OUTPUT / 'evaluation.json' if OUTPUT != ASSETS else ROOT / 'ml' / 'evaluation.json').write_text(json.dumps(report, indent=2))
    print('Independent evaluation:', report, flush=True)


if __name__ == '__main__':
    main()
