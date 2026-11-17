"""Regenerates test/corpus/real/ from RepCount-A clips + MediaPipe Pose Landmarker.

    pip install mediapipe opencv-python-headless pylance
    python -P tool/corpus/extract_real.py            # all clips
    python -P tool/corpus/extract_real.py stu7_66    # only the named clips

Video is fetched into a scratch dir OUTSIDE the repo (default %TEMP%/reveille_corpus)
and never written into it; only landmark coordinates are stored. See
test/corpus/real/README.md for sources, licence and caveats.
"""
import json
import os
import sys
import tempfile
import urllib.request

import cv2
import lance
import mediapipe as mp

HF = 'hf://datasets/lmms-lab-eval/repcounta-lance/data/%s.lance'
MODEL = ('https://storage.googleapis.com/mediapipe-models/pose_landmarker/'
         'pose_landmarker_full/float16/latest/pose_landmarker_full.task')
LICENCE = ('RepCount-A (Hu et al., TransRAC, CVPR 2022): released by the authors for '
           'academic research use; no formal open licence. Derived landmarks only.')
SCRATCH = os.environ.get('REVEILLE_CORPUS_SCRATCH',
                         os.path.join(tempfile.gettempdir(), 'reveille_corpus'))
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'test', 'corpus', 'real')

# clip id -> (exercise, view). Hand-picked from contact sheets: one person, mostly
# full body. Negatives are other RepCount-A classes; their truthReps is forced to 0.
CLIPS = {
    'stu7_66': ('squat', 'front'), 'stu5_71': ('squat', 'front'),
    'stu10_67': ('squat', 'diagonal'), 'stu7_65': ('squat', 'front'),
    'train3946': ('squat', 'front'), 'stu6_57': ('squat', 'diagonal'),
    'stu8_71': ('squat', None), 'stu6_63': ('squat', None),
    'stu6_65': ('squat', None), 'stu5_68': ('squat', None),
    'stu5_24': ('jumping_jack', 'front'), 'stu9_32': ('jumping_jack', 'front'),
    'stu5_21': ('jumping_jack', 'front'), 'stu6_17': ('jumping_jack', 'front'),
    'stu4_22': ('jumping_jack', 'front'), 'stu6_21': ('jumping_jack', 'front'),
    'stu5_22': ('jumping_jack', 'front'), 'stu1_27': ('jumping_jack', 'front'),
    'stu10_25': ('jumping_jack', 'front'), 'stu6_15': ('jumping_jack', None),
    'stu9_31': ('jumping_jack', None), 'stu7_30': ('jumping_jack', None),
    'stu9_34': ('jumping_jack', None), 'stu8_28': ('jumping_jack', None),
    'stu5_45': ('pushup', 'side'), 'stu10_42': ('pushup', 'side'),
    'stu8_43': ('pushup', 'side'), 'stu4_45': ('pushup', 'front-diagonal'),
    'train2716': ('pushup', 'diagonal'), 'stu8_42': ('pushup', 'diagonal'),
    'stu1_47': ('pushup', 'front-diagonal'), 'train2748': ('pushup', 'diagonal'),
    'stu6_47': ('pushup', 'side'), 'stu10_48': ('pushup', 'side'),
    'stu6_7': ('negative', None), 'stu1_17': ('negative', None),
    'stu2_57': ('negative', None), 'stu1_40': ('negative', None),
    'stu2_5': ('negative', None),
}


def fetch(ids):
    """Downloads the wanted clips' bytes and returns {id: metadata row}."""
    vdir = os.path.join(SCRATCH, 'video')
    os.makedirs(vdir, exist_ok=True)
    meta = {}
    for split in ('validation', 'test'):
        ds = lance.dataset(HF % split)
        rows = ds.to_table(columns=['video_id', 'action_type', 'count',
                                    'cycle_bounds_json', 'video_size_bytes']).to_pylist()
        for i, r in enumerate(rows):
            if r['video_id'] not in ids:
                continue
            meta[r['video_id']] = r
            path = os.path.join(vdir, r['video_id'] + '.mp4')
            if os.path.exists(path) and os.path.getsize(path) == r['video_size_bytes']:
                continue
            blob = ds.take_blobs('video_blob', indices=[i])[0]
            data = blob.read()
            assert len(data) == r['video_size_bytes'], r['video_id']
            with open(path, 'wb') as f:
                f.write(data)
    missing = set(ids) - set(meta)
    assert not missing, f'not in RepCount-A val/test: {missing}'
    return meta


def extract(clip, row, model):
    exercise, view = CLIPS[clip]
    bounds = json.loads(row['cycle_bounds_json'] or '[]')
    ends = bounds[1::2]  # annotation is start,end frame index per cycle
    assert len(ends) == row['count'], f'{clip}: count/bounds mismatch'
    cap = cv2.VideoCapture(os.path.join(SCRATCH, 'video', clip + '.mp4'))
    fps = cap.get(cv2.CAP_PROP_FPS)
    opts = mp.tasks.vision.PoseLandmarkerOptions(
        base_options=mp.tasks.BaseOptions(model_asset_path=model),
        running_mode=mp.tasks.vision.RunningMode.VIDEO, num_poses=1)
    samples, last_t, hits = [], -1, 0
    with mp.tasks.vision.PoseLandmarker.create_from_options(opts) as pose:
        idx = 0
        while True:
            ok, frame = cap.read()
            if not ok:
                break
            # Container timestamp; falls back to idx/fps when it is not monotonic.
            t = int(round(cap.get(cv2.CAP_PROP_POS_MSEC)))
            if t <= last_t:
                t = max(last_t + 1, int(round(idx * 1000 / fps)))
            last_t = t
            img = mp.Image(image_format=mp.ImageFormat.SRGB,
                           data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
            res = pose.detect_for_video(img, t)
            lm = [0] * 99
            if res.pose_landmarks:
                hits += 1
                lm = []
                for p in res.pose_landmarks[0]:
                    lm += [round(min(1, max(0, p.x)), 4), round(min(1, max(0, p.y)), 4),
                           round(min(1, max(0, p.visibility or 0)), 2)]
            s = {'t': t, 'lm': lm}
            if exercise != 'negative':
                s['truth'] = sum(1 for e in ends if e <= idx)
            samples.append(s)
            idx += 1
    assert samples, f'{clip}: no frames decoded'
    truth = 0 if exercise == 'negative' else row['count']
    # Annotated end frames can sit past the last decodable frame; that would make
    # the cumulative truth disagree with truthReps, so fail loudly instead.
    assert exercise == 'negative' or samples[-1]['truth'] == truth, \
        f'{clip}: final cumulative truth {samples[-1]["truth"]} != {truth}'
    doc = {'version': 1, 'exercise': exercise,
           'source': f'RepCount-A {clip} ({row["action_type"]})', 'licence': LICENCE,
           'fps': round(fps, 3), 'landmarkCount': 33, 'truthReps': truth}
    if view:
        doc['view'] = view
    doc['samples'] = samples
    out = os.path.join(OUT, exercise)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, f'repcount_{clip}.json'), 'w') as f:
        json.dump(doc, f, separators=(',', ':'))
    print(f'{exercise}\t{clip}\treps={truth}\tfps={fps:.2f}\tframes={len(samples)}'
          f'\tdetected={hits / len(samples):.2f}\tview={view}', flush=True)


def main():
    ids = sys.argv[1:] or list(CLIPS)
    os.makedirs(SCRATCH, exist_ok=True)
    model = os.path.join(SCRATCH, 'pose_landmarker_full.task')
    if not os.path.exists(model):
        urllib.request.urlretrieve(MODEL, model)
    meta = fetch(ids)
    for clip in ids:
        try:
            extract(clip, meta[clip], model)
        except AssertionError as e:
            print(f'SKIP {e}', flush=True)


if __name__ == '__main__':
    main()
