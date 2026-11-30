# 生成在模拟器上跑的多点触控脚本：直接往触摸屏设备写 input_event（要 adb root），比 input swipe 多了多指和按住再移动。
# 用法：touch.py <手指数> x1 y1 x2 y2 <秒> [按住秒数]
#   坐标用 360×800 截图里的（×3 即 1080×2400）；多指时各指横向错开 60；按住秒数 = 按下后先停多久再开始移动；秒为 0 就是原地按住再松开
# 按下、开始移动、抬起前各打一行设备上的时刻（和 Mac 同一个钟），对 rec 录到的事件用。
# 每帧用一次 printf 把整帧（几个 input_event 加一个 SYN）一口气写进设备，约 60 帧每秒；sendevent 每个事件起一个进程，一帧要一百多毫秒，滑不快。
# 设备坐标 0..32767 铺满屏幕。不给压力和接触面积，安卓会当成悬停（HOVER），不算按下
import struct
import sys

DEVICE = '/dev/input/event1'  # virtio_input_multi_touch_1：pixel_7 模拟器的主触摸屏
FRAME = 1 / 60
EV_SYN, EV_ABS = 0, 3
SLOT, TRACKING_ID, POSITION_X, POSITION_Y, PRESSURE, TOUCH_MAJOR, TOOL_TYPE = 0x2f, 0x39, 0x35, 0x36, 0x3a, 0x30, 0x37

fingers, x1, y1, x2, y2 = map(int, sys.argv[1:6])
seconds = float(sys.argv[6])
hold = float(sys.argv[7]) if len(sys.argv) > 7 else 0
frames = max(round(seconds / FRAME), 1) if seconds > 0 else 0
lines = []


def frame(events):
    """一帧：几个 (类型, 编码, 值)，最后补 SYN_REPORT。arm64 的 input_event 是 16 字节时间（填 0，内核盖章）+ 2+2+4"""
    data = b''.join(struct.pack('<qqHHi', 0, 0, kind, code, value) for kind, code, value in events + [(EV_SYN, 0, 0)])
    lines.append("printf '" + ''.join(f'\\{b:03o}' for b in data) + f"' > {DEVICE}")


def device_x(v): return int(v * 3 * 32767 / 1080)
def device_y(v): return int(v * 3 * 32767 / 2400)


offsets = [(i - (fingers - 1) / 2) * 60 for i in range(fingers)]
for f in range(frames + 1):
    k = f / max(frames, 1)
    events = []
    for i, dx in enumerate(offsets):
        events.append((EV_ABS, SLOT, i))
        if f == 0:
            events += [(EV_ABS, TRACKING_ID, 100 + i), (EV_ABS, TOOL_TYPE, 0), (EV_ABS, TOUCH_MAJOR, 8), (EV_ABS, PRESSURE, 512)]
        events += [(EV_ABS, POSITION_X, device_x(x1 + dx + (x2 - x1) * k)), (EV_ABS, POSITION_Y, device_y(y1 + (y2 - y1) * k))]
    if f == 0:
        lines.append('echo "按下 $(date +%T.%N | cut -c1-12)"')
    elif f == 1:
        lines.append('echo "移动 $(date +%T.%N | cut -c1-12)"')
    frame(events)
    if f == 0 and hold:
        lines.append(f'sleep {hold}')
    elif f < frames:
        lines.append(f'sleep {FRAME:.4f}')
lines.append('echo "抬起 $(date +%T.%N | cut -c1-12)"')
frame([e for i in range(fingers) for e in [(EV_ABS, SLOT, i), (EV_ABS, TRACKING_ID, -1)]])
print('\n'.join(lines))
