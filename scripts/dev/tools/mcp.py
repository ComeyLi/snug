# 直接用 stdio 调远控的 MCP（不经 Claude Code），同一个桥进程里按顺序调几个工具：
#   mcp.py <工具> ['{"参数":"值"}'] [<工具> …]      工具名写 sleep 时按 {"s": 秒} 停一下
# 默认连连控；别的 stdio MCP 用环境变量 LAB_MCP 换命令（空格分隔）
import json
import os
import select
import subprocess
import sys
import time

command = os.environ.get('LAB_MCP', '/Applications/AskLink.app/Contents/MacOS/AskLink --mcp').split()
bridge = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)


def send(message):
    bridge.stdin.write((json.dumps(message) + '\n').encode())
    bridge.stdin.flush()


def receive(request_id, timeout=30):
    deadline = time.time() + timeout
    while time.time() < deadline:
        if select.select([bridge.stdout], [], [], 0.5)[0]:
            line = bridge.stdout.readline()
            if not line:
                return None
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if message.get('id') == request_id:
                return message
    return None


send({'jsonrpc': '2.0', 'id': 0, 'method': 'initialize',
      'params': {'protocolVersion': '2025-06-18', 'capabilities': {}, 'clientInfo': {'name': 'snug-lab', 'version': '0'}}})
receive(0)
send({'jsonrpc': '2.0', 'method': 'notifications/initialized'})

args, request_id = sys.argv[1:], 1
while args:
    name, args = args[0], args[1:]
    params = {}
    if args and args[0].startswith('{'):
        params, args = json.loads(args[0]), args[1:]
    if name == 'sleep':
        time.sleep(params.get('s', 1))
        continue
    send({'jsonrpc': '2.0', 'id': request_id, 'method': 'tools/call', 'params': {'name': name, 'arguments': params}})
    reply = receive(request_id)
    request_id += 1
    stamp = time.strftime('%H:%M:%S')
    if not reply:
        print(f'[{stamp}] {name}: 无响应')
        continue
    result = reply.get('result') or {}
    text = ''.join(c.get('text', '') for c in result.get('content', []) if c.get('type') == 'text')
    failed = result.get('isError') or 'error' in reply
    print(f'[{stamp}] {name}{" ✗" if failed else ""}: {text or reply.get("error")}')

bridge.terminate()
try:
    bridge.wait(3)
except subprocess.TimeoutExpired:
    bridge.kill()
