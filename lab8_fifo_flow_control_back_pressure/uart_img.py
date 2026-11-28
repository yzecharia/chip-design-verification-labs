import serial
import re
import time

port = '/dev/tty.usbserial-210292BE39B31'
run_10_times = True
num_runs = 5 if run_10_times else 1
baud_rate = 1843200
baud_rate = 1000000
ser = serial.Serial()
ser.port = port
ser.baudrate = baud_rate
ser.rtscts = False
# ser.set_buffer_size(rx_size=256*1024, tx_size=256*1024)
ser.open()
# ser = serial.Serial(port, baud_rate, timeout=10)

image_width = 256
image_height = 256
image_width_ext = 2*image_width + 1
image_width_ext_bytes = image_width_ext * 8
image_ext_bytes = image_width_ext * image_height
print(f"Num of bytes per row: {image_width_ext}, total: {image_ext_bytes}")

image = [[(0, 0, 0)] * image_width for _ in range(image_height)]
# print(image)
# print([0] * image_width)

# Read UART data
print("Capturing UART data...")
msg_bytes = 16
start_cmd = bytes([ord('{'), ord('W'), 0x00, 0x00, 0x08, ord(','),
                   ord('V'), 0x00, 0x00, 0x00, ord(','),
                   ord('V'), 0x00, 0x00, 0x01, ord('}')])
print(f"start cmd: {start_cmd}")

# Read img_tx_monitor (IMG RGF = 0, offset = 4): the read clears complete and error
def read_status():
    read_cmd = bytes([ord('{'), ord('R'), 0x00, 0x00, 0x04, ord('}')])
    ser.reset_input_buffer()
    ser.timeout = 2
    ser.write(read_cmd)
    reply = ser.read(msg_bytes)
    print(f"read reply: {reply}")
    if len(reply) == msg_bytes:
        status = (reply[8] << 24) | (reply[9] << 16) | (reply[13] << 8) | reply[14]
        print(f"busy: {(status >> 22) & 1}, error: {(status >> 21) & 1}, complete: {(status >> 20) & 1}, col: {(status >> 10) & 0x3FF}, row: {status & 0x3FF}")

results = []
for run in range(num_runs):
    print(f"\n===== Run {run + 1} of {num_runs} =====")
    image = [[(0, 0, 0)] * image_width for _ in range(image_height)]
    print("Status before start:")
    read_status()

    ser.reset_input_buffer()
    image_bytes = image_width * image_height * msg_bytes
    ser.timeout = 2 * image_bytes * 10 / baud_rate + 3
    start_time = time.perf_counter()
    ser.write(start_cmd)
    # line = ser.readline().decode('ascii')
    # print(ser.read(2))
    # exit()

    chunk = ser.read(image_bytes)
    end_time = time.perf_counter()
    print(f"Chunk length: {(len(chunk))}")

    print("Status after the image:")
    read_status()
    # print(chunk)
    # exit()

    num_pixel = image_width * image_height
    col_idx=0
    row_idx = 0
    # print(chunk[0:image_width_ext-2:2])

    for i in range(len(chunk) // msg_bytes):
        msg = chunk[i*msg_bytes:(i+1)*msg_bytes]
        row_idx = int.from_bytes(msg[2:5], 'big')
        col_idx = int.from_bytes(msg[7:10], 'big')
        if row_idx < image_height and col_idx < image_width:
            image[row_idx][col_idx] = (msg[12], msg[13], msg[14])
            # if col_idx == image_width-1:
            #     nline = ser.read(2) # New line
            #     print(f"row: {row_idx}, col: {col_idx}, nline: {nline}")
            # else:
            #     _ = ser.read(1) # Space after char
        # print(pix_row)
        # print(image[row_idx])
        # exit()

    # print(image)
    # exit()

    with open("image.ppm", "w") as f:
        f.write("P3\n")
        f.write(f"{image_width} {image_height}\n")
        f.write("255\n")
        for row in image:
            f.write(" ".join(f"{pix[0]} {pix[1]} {pix[2]}" for pix in row)+ "\n")
            # f.write(" ".join(str(pixel) for pixel in row) + "\n")

    print("Image saved as image.ppm")
    print(f"Transfer time: {end_time - start_time:.3f} seconds")
    results.append((len(chunk) == image_bytes, len(chunk), end_time - start_time))

print(f"Closing COM")
ser.close()

print("\n===== Summary =====")
for run, (ok, length, seconds) in enumerate(results):
    print(f"Run {run + 1}: {'OK' if ok else 'FAIL'}, bytes: {length}, time: {seconds:.3f} seconds")
print(f"Passed {sum(1 for r in results if r[0])} of {num_runs}")
