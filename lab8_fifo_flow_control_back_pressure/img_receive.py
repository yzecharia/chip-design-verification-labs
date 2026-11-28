"""
Lab 8 - receive the ROM image from the Nexys A7 over UART.

Usage:   python img_receive.py COM6
Needs:   pip install pyserial pillow      (pillow is optional, for PNG output)

Flow:
  1. Read img_status  -> check ready, get width/height
  2. Write img_ctrl.start = 1  -> FPGA starts sending pixels
  3. Receive width*height pixel messages (16 bytes each)
  4. Check coordinates, build the image, save image.png (or image.ppm)
  5. Read img_tx_monitor -> check complete / error

Message formats (16 bytes, binary values):
  write   : { W a2 a1 a0 , V 00 d3 d2 , V 00 d1 d0 }
  read    : { R a2 a1 a0 }                         (6 bytes)
  reply   : { R a2 a1 a0 , V 00 d3 d2 , V 00 d1 d0 }
  pixel   : { R r2 r1 r0 , C c2 c1 c0 , P  R  G  B }
Address = RGF select byte (0 = IMG RGF, 1 = FIFO RGF) + 16-bit offset.
"""
import sys
import time
import serial

PORT = sys.argv[1] if len(sys.argv) > 1 else "COM6"
BAUD = 1_000_000                      # must match lab8_definitions.svh (non-SIM)
MSG_BYTES = 16

IMG_RGF = 0
IMG_STATUS = 0x0000
IMG_TX_MONITOR = 0x0004
IMG_CTRL = 0x0008


# ---------------------------------------------------------------- commands
def addr_bytes(rgf, offset):
    a = (rgf << 16) | offset
    return [(a >> 16) & 0xFF, (a >> 8) & 0xFF, a & 0xFF]


def write_cmd(rgf, offset, data):
    return bytes([ord('{'), ord('W'), *addr_bytes(rgf, offset), ord(','),
                  ord('V'), 0, (data >> 24) & 0xFF, (data >> 16) & 0xFF, ord(','),
                  ord('V'), 0, (data >> 8) & 0xFF, data & 0xFF, ord('}')])


def read_cmd(rgf, offset):
    return bytes([ord('{'), ord('R'), *addr_bytes(rgf, offset), ord('}')])


def read_reg(ser, rgf, offset):
    ser.reset_input_buffer()
    ser.write(read_cmd(rgf, offset))
    msg = ser.read(MSG_BYTES)
    if len(msg) != MSG_BYTES or msg[0] != ord('{') or msg[15] != ord('}'):
        raise RuntimeError(f"bad read reply: {msg.hex(' ') if msg else '(nothing)'}")
    return (msg[8] << 24) | (msg[9] << 16) | (msg[13] << 8) | msg[14]


# ---------------------------------------------------------------- main
with serial.Serial(PORT, BAUD, timeout=2, rtscts=True) as ser:
    if hasattr(ser, "set_buffer_size"):           # Windows: bigger driver buffer
        ser.set_buffer_size(rx_size=1 << 20, tx_size=4096)

    # 1. status
    status = read_reg(ser, IMG_RGF, IMG_STATUS)
    ready = (status >> 20) & 1
    width = (status >> 10) & 0x3FF
    height = status & 0x3FF
    print(f"img_status = 0x{status:08X}  ready={ready} width={width} height={height}")
    if not ready:
        sys.exit("Image not ready (complete/error set from a previous run?). "
                 "Press CPU RESET on the board and run again.")

    n_pix = width * height
    total = n_pix * MSG_BYTES

    # 2. start
    ser.reset_input_buffer()
    ser.write(write_cmd(IMG_RGF, IMG_CTRL, 1))
    print(f"start sent, receiving {n_pix} pixels ({total} bytes)...")

    # 3. receive
    ser.timeout = 0.5
    buf = bytearray()
    t0 = time.time()
    last = t0
    while len(buf) < total:
        chunk = ser.read(min(65536, total - len(buf)))
        if chunk:
            buf += chunk
            last = time.time()
            print(f"\r  {len(buf) * 100 // total:3d}%", end="")
        elif time.time() - last > 3:
            print("\n  stream stopped (3 s without data)")
            break
    dt = time.time() - t0
    print(f"\nreceived {len(buf)} bytes in {dt:.1f} s")

# 4. parse
img = [[(0, 0, 0)] * width for _ in range(height)]
got = 0
bad_frame = 0
bad_order = 0
exp_row, exp_col = 0, 0
for i in range(0, len(buf) - MSG_BYTES + 1, MSG_BYTES):
    m = buf[i:i + MSG_BYTES]
    if not (m[0] == ord('{') and m[1] == ord('R') and m[6] == ord('C')
            and m[11] == ord('P') and m[15] == ord('}')):
        bad_frame += 1
        continue
    row = (m[2] << 16) | (m[3] << 8) | m[4]
    col = (m[7] << 16) | (m[8] << 8) | m[9]
    if (row, col) != (exp_row, exp_col):
        bad_order += 1
    if row < height and col < width:
        img[row][col] = (m[12], m[13], m[14])
        got += 1
    exp_col = col + 1
    exp_row = row
    if exp_col == width:
        exp_col, exp_row = 0, row + 1

print(f"pixels ok: {got}/{n_pix}, bad frames: {bad_frame}, out of order: {bad_order}")

# save
try:
    from PIL import Image
    out = Image.new("RGB", (width, height))
    out.putdata([p for r in img for p in r])
    out.save("image.png")
    print("saved image.png")
except ImportError:
    with open("image.ppm", "w") as f:
        f.write(f"P3\n{width} {height}\n255\n")
        for r in img:
            f.write(" ".join(f"{p[0]} {p[1]} {p[2]}" for p in r) + "\n")
    print("saved image.ppm (install pillow for PNG)")

# 5. monitor
with serial.Serial(PORT, BAUD, timeout=2, rtscts=True) as ser:
    try:
        mon = read_reg(ser, IMG_RGF, IMG_TX_MONITOR)
        print(f"img_tx_monitor = 0x{mon:08X}  "
              f"row={mon & 0x3FF} col={(mon >> 10) & 0x3FF} "
              f"complete={(mon >> 20) & 1} error={(mon >> 21) & 1} busy={(mon >> 22) & 1}")
    except RuntimeError as e:
        print(e)
