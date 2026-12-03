"""One-command full rebuild. The portrait render follows landscape validation."""
import argparse
from audio import generate
from render import previews, render
from qa import verify

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--main-only',action='store_true');args=parser.parse_args()
    previews()
    generate()
    render()
    verify()
    if not args.main_only:
        previews(True)
        render(True)
        verify(True)
