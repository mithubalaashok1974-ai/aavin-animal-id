"""Train a lightweight HOG/SVM muzzle crop suggestion from ACI boxes."""
import json
import random
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / 'datasets' / 'raw' / 'aci-subset'
RNG = random.Random(71)
HOG = cv2.HOGDescriptor((64, 48), (16, 16), (8, 8), (8, 8), 9)


def examples():
    rows = []
    for path in sorted((DATA / 'images').glob('*.jpg')):
        file = DATA / 'labels' / path.with_suffix('.txt').name
        if not file.exists():
            continue
        boxes = [list(map(float, line.split())) for line in file.read_text().splitlines() if line.strip()]
        muzzles = [box[1:] for box in boxes if len(box) == 5 and int(box[0]) == 5]
        if muzzles:
            rows.append((path, muzzles))
    RNG.shuffle(rows)
    return rows


def absolute(box, w, h):
    x, y, ww, hh = box
    return ((x - ww / 2) * w, (y - hh / 2) * h, ww * w, hh * h)


def iou(a, b):
    x, y, w, h = a
    xx, yy, ww, hh = b
    area = max(0, min(x + w, xx + ww) - max(x, xx)) * max(0, min(y + h, yy + hh) - max(y, yy))
    return area / max(1, w * h + ww * hh - area)


def crop(image, box, expansion=1.15):
    x, y, w, h = box
    cx, cy = x + w / 2, y + h / 2
    w, h = max(w, h * 4 / 3) * expansion, max(h, w * 3 / 4) * expansion
    x1, y1 = max(0, int(cx - w / 2)), max(0, int(cy - h / 2))
    x2, y2 = min(image.shape[1], int(cx + w / 2)), min(image.shape[0], int(cy + h / 2))
    return image[y1:y2, x1:x2]


def feature(image):
    return HOG.compute(cv2.resize(image, (64, 48))).ravel()


def main():
    rows = examples()
    train, test = rows[:int(len(rows) * .8)], rows[int(len(rows) * .8):]
    x, y = [], []
    for path, boxes in train:
        image = cv2.imread(str(path), cv2.IMREAD_GRAYSCALE)
        h, w = image.shape
        absolute_boxes = [absolute(box, w, h) for box in boxes]
        for box in absolute_boxes:
            patch = crop(image, box)
            if min(patch.shape) < 12:
                continue
            for variant in (patch, cv2.flip(patch, 1)):
                x.append(feature(variant)); y.append(1)
            for _ in range(15):
                scale = RNG.uniform(.7, 1.5)
                bw = min(w - 1, max(16, int(box[2] * scale)))
                bh = min(h - 1, max(12, int(bw * .75)))
                candidate = (RNG.randrange(max(1, w - bw)), RNG.randrange(max(1, h - bh)), bw, bh)
                if max(iou(candidate, p) for p in absolute_boxes) < .08:
                    a, b, c, d = candidate
                    x.append(feature(image[b:b+d, a:a+c])); y.append(-1)
    data, labels = np.float32(x), np.int32(y)
    svm = cv2.ml.SVM_create()
    svm.setType(cv2.ml.SVM_C_SVC)
    svm.setKernel(cv2.ml.SVM_LINEAR)
    svm.setC(.05)
    svm.setClassWeights(np.float32([1., max(1, np.sum(labels == -1) / np.sum(labels == 1))]))
    svm.train(data, cv2.ml.ROW_SAMPLE, labels)
    rho, alpha, indexes = svm.getDecisionFunction(0)
    weights = (alpha @ svm.getSupportVectors()[indexes.ravel()]).ravel()
    bias = -rho
    raw = data @ weights + bias
    if raw[labels == 1].mean() < raw[labels == -1].mean():
        weights, bias = -weights, -bias
    detector = np.float32(np.append(weights, bias))
    HOG.setSVMDetector(detector)
    candidates = []
    for path, boxes in test:
        image = cv2.imread(str(path), cv2.IMREAD_GRAYSCALE)
        h, w = image.shape
        scale = min(1, 640 / max(w, h))
        image = cv2.resize(image, (round(w * scale), round(h * scale)))
        detected, scores = HOG.detectMultiScale(image, -.1, (8, 8), (8, 8), 1.09, 1)
        if len(detected):
            idx = int(np.argmax(scores))
            overlap = max(iou(detected[idx], absolute(box, image.shape[1], image.shape[0])) for box in boxes)
            candidates.append((float(scores[idx]), overlap))
        else:
            candidates.append((-99., 0.))
    print('Validation image count:', len(test), 'top box IoU >= .3:', sum(overlap >= .3 for _, overlap in candidates))
    for threshold in [0, .3, .6, .9, 1.2, 1.5, 2.0]:
        suggested = [overlap for score, overlap in candidates if score >= threshold]
        print('Threshold', threshold, 'suggested', len(suggested), 'usable', sum(overlap >= .3 for overlap in suggested))
    (ROOT / 'ml' / 'locator-experiment.json').write_text(json.dumps({'weights': detector.tolist(), 'validation': candidates, 'trainImages': len(train), 'testImages': len(test)}))


if __name__ == '__main__':
    main()
