import json
import hashlib
from pathlib import Path

import cv2

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / 'datasets' / 'raw'
REFERENCE = ROOT / 'app' / 'assets' / 'reference'


def main():
    images = REFERENCE / 'images'
    images.mkdir(parents=True, exist_ok=True)
    entries = []
    train = RAW / 'mcnd-train' / 'train'
    test = RAW / 'mcnd-test' / 'test'
    identities = sorted(path for path in train.iterdir() if path.is_dir())[:8]
    for i, identity in enumerate(identities, 1):
        entry = {'label': f'{i:02d}', 'sourceId': identity.name, 'images': []}
        reference_hashes = {hashlib.sha256(photo.read_bytes()).digest() for photo in identity.glob('*.jpg')}
        for folder, prefix in ((identity, 'Reference'), (test / identity.name, 'Alternate')):
            for j, photo in enumerate(sorted(folder.glob('*.jpg')), 1):
                if prefix == 'Alternate' and hashlib.sha256(photo.read_bytes()).digest() in reference_hashes:
                    continue
                image = cv2.imread(str(photo))
                h, w = image.shape[:2]
                if max(h, w) > 1000:
                    ratio = 1000 / max(h, w)
                    image = cv2.resize(image, (round(w * ratio), round(h * ratio)), interpolation=cv2.INTER_AREA)
                target = images / f'{identity.name}_{prefix.lower()}_{j}.jpg'
                cv2.imwrite(str(target), image, [cv2.IMWRITE_JPEG_QUALITY, 94])
                entry['images'].append({'asset': f'assets/reference/images/{target.name}', 'label': f'{prefix} {j}', 'original': photo.name})
        entries.append(entry)
    (REFERENCE / 'library.json').write_text(json.dumps(entries, indent=2))
    print(f'Prepared {sum(len(e["images"]) for e in entries)} photographs across {len(entries)} animals.')


if __name__ == '__main__':
    main()
