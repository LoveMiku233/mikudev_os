# Source from the repository root.
BOARD=${BOARD:-imx6ull}
if [[ ! $BOARD =~ ^[a-zA-Z0-9_-]+$ || ! -f bsp/$BOARD/board.conf ]]; then
    printf 'Unknown BSP: %s\n' "$BOARD" >&2
    exit 2
fi
BSP=bsp/$BOARD
source "$BSP/board.conf"
OUT="$PWD/out/$BOARD"
export BOARD ARCH
