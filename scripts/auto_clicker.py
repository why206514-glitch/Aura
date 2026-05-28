"""
Aura Auto Clicker v4
====================
F6 = 启停  F7 = 切换左右键  F8 = 退出  上/下 = 调速
"""
import sys
import time
import pyautogui
import keyboard

# ========== 状态 ==========
clicking = False
right_click = False
interval = 0.1
count = 0


def status():
    btn = "R" if right_click else "L"
    cps = 1.0 / interval if interval > 0 else 0
    st = "ON" if clicking else "OFF"
    sys.stdout.write(
        f"\r  [{st}]  btn:{btn}  {cps:.0f}cps  clicks:{count}   "
        f"F6:on/off F7:L/R Up/Dn:speed F8:exit  "
    )
    sys.stdout.flush()


print("""
  ======================================
        Aura Auto Clicker v4
  ======================================
  F6       Start / Stop
  F7       Left <-> Right Click
  Up/Down  Speed Up / Slow Down
  F8       Exit
  ======================================
  Move mouse to target, press F6.
""")

status()  # 立即显示初始状态

# 防抖：记录上次按键时间，避免一次按键触发多次
last_f6 = 0
last_f7 = 0

while True:
    # ===== F8 退出 =====
    if keyboard.is_pressed("f8"):
        break

    # ===== F6 启停（防抖 300ms）=====
    if keyboard.is_pressed("f6") and time.time() - last_f6 > 0.3:
        last_f6 = time.time()
        clicking = not clicking
        if clicking:
            print("\n  >>> 连点开始 <<<")
        else:
            print("\n  >>> 已暂停 <<<")
        status()

    # ===== F7 切换左右键（防抖 300ms）=====
    if keyboard.is_pressed("f7") and time.time() - last_f7 > 0.3:
        last_f7 = time.time()
        right_click = not right_click
        status()

    # ===== 调速 =====
    if keyboard.is_pressed("up"):
        interval = max(0.02, interval - 0.02)
        status()
        time.sleep(0.15)
    if keyboard.is_pressed("down"):
        interval = min(1.0, interval + 0.02)
        status()
        time.sleep(0.15)

    # ===== 执行点击 =====
    if clicking:
        btn = "right" if right_click else "left"
        pyautogui.click(button=btn)
        count += 1
        # 频繁更新终端在高速连点时太卡，只在每 20 次点一次
        if count % 20 == 0:
            status()

    time.sleep(interval if clicking else 0.05)

print(f"\n  Exited. Total clicks: {count}")
