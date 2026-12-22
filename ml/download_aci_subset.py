"""Extract a selected set of public ACI files using HTTP range reads.

The publisher's archive is 7.4 GiB, so for the initial offline application
we keep the selected source photographs and their exact annotation files.
"""
import concurrent.futures
import io
import json
import re
import struct
import subprocess
import threading
import time
import zipfile
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
URL = 'https://data.mendeley.com/public-api/zip/rzyc5ssvzx/download/2'
SELECTED = ROOT / 'ml' / 'aci-selection.json'
DESTINATION = ROOT / 'datasets' / 'raw' / 'aci-subset'


class PublicArchive(io.RawIOBase):
    def __init__(self):
        self.lock = threading.Lock()
        self.position = 0
        self.refresh()

    def refresh(self):
        headers = subprocess.check_output(['curl.exe', '-fsSL', '--max-time', '30', '--range', '0-0', '--max-filesize', '1', '-D', '-', '-o', 'NUL', URL], text=True)
        location = re.search(r'^location:\s*(.+)$', headers, re.M | re.I)
        self.url = location.group(1).strip() if location else URL
        self.renew_at = time.monotonic() + 230
        match = re.findall(r'^content-range:\s*bytes\s+\d+-\d+/(\d+)', headers, re.M | re.I)
        self.length = int(match[-1])

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.position

    def seek(self, offset, whence=io.SEEK_SET):
        self.position = offset if whence == io.SEEK_SET else self.position + offset if whence == io.SEEK_CUR else self.length + offset
        return self.position

    def range(self, first, size):
        if size <= 0:
            return b''
        for attempt in range(3):
            with self.lock:
                if time.monotonic() >= self.renew_at:
                    self.refresh()
                url = self.url
            data = subprocess.run(['curl.exe', '-fsS', '--max-time', '45', '--range', f'{first}-{first + size - 1}', '--max-filesize', str(size), url], capture_output=True)
            if data.returncode == 0 and len(data.stdout) == size:
                return data.stdout
            time.sleep(1 + attempt)
        raise IOError('Archive range request failed')

    def read(self, size=-1):
        size = self.length - self.position if size < 0 else min(size, self.length - self.position)
        data = self.range(self.position, size)
        self.position += len(data)
        return data


def main():
    selected = json.loads(SELECTED.read_text(encoding='utf-8-sig'))
    for folder in ['images', 'labels']:
        (DESTINATION / folder).mkdir(parents=True, exist_ok=True)
    archive = PublicArchive()
    with zipfile.ZipFile(archive) as source:
        entries = {Path(item.filename).name: item for item in source.infolist() if not item.is_dir()}
    print(f'Public archive contains {len(entries)} file entries.', flush=True)

    def download(row):
        for name, folder in [('image', 'images'), ('label', 'labels')]:
            item = entries[row[name]]
            destination = DESTINATION / folder / row[name]
            if destination.exists() and destination.stat().st_size == item.file_size:
                continue
            size = min(item.compress_size + 8192, archive.length - item.header_offset)
            data = archive.range(item.header_offset, size)
            header = struct.unpack_from('<IHHHHHIIIHH', data)
            if header[0] != 0x04034b50:
                raise ValueError('Invalid ZIP local entry')
            start = 30 + header[-2] + header[-1]
            compressed = data[start:start + item.compress_size]
            result = zlib.decompress(compressed, -15) if item.compress_type == zipfile.ZIP_DEFLATED else compressed
            if len(result) != item.file_size or (zlib.crc32(result) & 0xffffffff) != item.CRC:
                raise ValueError('Archive integrity check failed')
            destination.write_bytes(result)
        return row['image']

    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
        for i, _ in enumerate(executor.map(download, selected), 1):
            if i % 25 == 0:
                print(f'{i}/{len(selected)} image-label pairs downloaded', flush=True)
    (DESTINATION / 'manifest.json').write_text(json.dumps([{k: value for k, value in row.items() if not k.endswith('Url')} for row in selected], indent=2))


if __name__ == '__main__':
    main()
