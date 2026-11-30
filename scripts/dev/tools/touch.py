# 生成在模拟器上跑的多点触控脚本：sendevent 直接写触摸屏设备（要 adb root），比 input swipe 多了多指和按住再移动。
# 用法：touch.py <手指数> x1 y1 x2 y2 <帧数> [按住秒数]
#   坐标用 360×800 截图里的（×3 即 1080×2400）；多指时各指横向错开 60；按住秒数 = 按下后先停多久再开始移动
# 设备坐标 0..32767 铺满屏幕。不给压力和接触面积，安卓会当成悬停（HOVER），不算按下
import sys

DEVICE = '/dev/input/event1'  # virtio_input_multi_touch_1：pixel_7 模拟器的主触摸屏
EV_SYN, EV_ABS = 0, 3
SLOT, TRACKING_ID, POSITION_X, POSITION_Y, PRESSURE, TOUCH_MAJOR, TOOL_TYPE = 0x2f, 0x39, 0x35, 0x36, 0x3a, 0x30, 0x37

fingers, x1, y1, x2, y2, frames = map(int, sys.argv[1:7])
hold = float(sys.argv[7]) if len(sys.argv) > 7 else 0
lines = []


def event(kind, code, value):
    lines.append(f'sendevent {DEVICE} {kind} {code} {value}')


def device_x(v): return int(v * 3 * 32767 / 1080)
def device_y(v): return int(v * 3 * 32767 / 2400)


offsets = [(i - (fingers - 1) / 2) * 60 for i in range(fingers)]
for f in range(frames + 1):
    k = f / max(frames, 1)
    for i, dx in enumerate(offsets):
        event(EV_ABS, SLOT, i)
        if f == 0:
            event(EV_ABS, TRACKING_ID, 100 + i)
            event(EV_ABS, TOOL_TYPE, 0)
            event(EV_ABS, TOUCH_MAJOR, 8)
            event(EV_ABS, PRESSURE, 512)
        event(EV_ABS, POSITION_X, device_x(x1 + dx + (x2 - x1) * k))
        event(EV_ABS, POSITION_Y, device_y(y1 + (y2 - y1) * k))
    event(EV_SYN, 0, 0)
    if f == 0 and hold:
        lines.append(f'sleep {hold}')
for i in range(fingers):
    event(EV_ABS, SLOT, i)
    event(EV_ABS, TRACKING_ID, -1)
event(EV_SYN, 0, 0)
print('\n'.join(lines))
