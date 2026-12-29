#!/usr/bin/env python3
"""06-photos 스크린샷용: 시뮬레이터 기본 사진에 여행 타임라인 기간의 찍은 날짜를 적어 새 폴더에 만든다.

  python3 scripts/make_flow_photos.py <IMG_0001.JPG … 가 든 폴더> <만들 폴더>

만든 폴더를 capture_screenshots.sh 의 FLOW_PHOTOS 로 준다. 날짜는 screenshot_demo 의 여행 타임라인
(2023-04-08 제주 … 2023-10-02 가을 숲) 사이에 들도록 골랐다.
"""
import pathlib, sys
from PIL import Image

TAKEN = [  # (원본, 찍은 때)
    ("IMG_0003.JPG", "2023:04:09 10:20:00"), ("IMG_0005.JPG", "2023:04:09 15:40:00"),
    ("IMG_0002.JPG", "2023:04:10 11:05:00"),
    ("IMG_0004.JPG", "2023:05:20 13:10:00"), ("IMG_0001.JPG", "2023:06:17 09:30:00"),
    ("IMG_0005.JPG", "2023:07:02 18:20:00"), ("IMG_0003.JPG", "2023:07:29 12:00:00"),
    ("IMG_0002.JPG", "2023:08:05 16:45:00"), ("IMG_0004.JPG", "2023:08:26 10:15:00"),
    ("IMG_0001.JPG", "2023:09:09 14:30:00"),
]

src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
for n, (name, taken) in enumerate(TAKEN, 1):
    image = Image.open(src / name)
    image.thumbnail((2400, 2400))
    exif = Image.Exif()
    exif[306] = taken                      # DateTime
    exif.get_ifd(0x8769)[36867] = taken    # DateTimeOriginal
    exif.get_ifd(0x8769)[36868] = taken    # DateTimeDigitized
    image.convert("RGB").save(out / f"flow-{n:02d}.jpg", quality=90, exif=exif)
    print(out / f"flow-{n:02d}.jpg", taken)
