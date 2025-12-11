# -*- coding: utf-8 -*-
"""
backend_mqtt.py
MQTT + Flask 后端：
- 订阅 /dtu_serial_rx
- 每条消息写入 test_data/ 下的单独 txt 文件
- 提供 REST API 给前端轮询展示和画轨迹
"""

import os
import threading
from datetime import datetime

from flask import Flask, jsonify, request
import paho.mqtt.client as mqtt

# ========== MQTT 配置 ==========
MQTT_BROKER = "47.101.130.178"
MQTT_PORT = 9003
MQTT_USER = "tsari"
MQTT_PASS = "tsari123"
MQTT_TOPIC = "/dtu_serial_rx"

# ========== 路径与文件 ==========
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
TEST_DATA_DIR = os.path.join(BASE_DIR, "test_data")
os.makedirs(TEST_DATA_DIR, exist_ok=True)

# ========== Flask 应用 ==========
app = Flask(__name__)

# ========== 全局状态 ==========
mqtt_client = None
mqtt_running = False
mqtt_lock = threading.Lock()

messages = []        # 最近收到的消息（供前端展示）
next_msg_id = 1      # 自增 ID，用于增量拉取


# ========== CORS：允许 file:// / 任意源访问 ==========
@app.after_request
def add_cors_headers(resp):
    resp.headers["Access-Control-Allow-Origin"] = "*"
    resp.headers["Access-Control-Allow-Headers"] = "Content-Type"
    resp.headers["Access-Control-Allow-Methods"] = "GET,POST,OPTIONS"
    return resp


# ========== MQTT 回调 ==========
def on_connect(client, userdata, flags, rc, properties=None):
    if rc == 0:
        print("✅ MQTT 连接成功")
        client.subscribe(MQTT_TOPIC)
        print("📡 已订阅主题:", MQTT_TOPIC)
    else:
        print("❌ MQTT 连接失败，rc =", rc)


def on_message(client, userdata, msg):
    """
    每收到一条消息：
    1. 写入 test_data 下单独 txt 文件
    2. 放入内存 messages，供前端轮询
    """
    global messages, next_msg_id

    payload_str = msg.payload.decode("utf-8", errors="replace")
    now = datetime.now()
    ts_str = now.strftime("%Y-%m-%d %H:%M:%S")

    # 1) 写文件 —— 文件名：YYYY_MM_DD_HH_MM_SS.txt
    filename = now.strftime("%Y_%m_%d_%H_%M_%S.txt")
    file_path = os.path.join(TEST_DATA_DIR, filename)

    try:
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(payload_str)
    except Exception as e:
        print("写入文件失败:", e)

    # 2) 写内存
    with mqtt_lock:
        msg_id = next_msg_id
        next_msg_id += 1
        messages.append({
            "id": msg_id,
            "timestamp": ts_str,
            "topic": msg.topic,
            "payload": payload_str,
        })
        # 防止内存无限涨，只保留最近 1000 条
        if len(messages) > 1000:
            messages = messages[-1000:]


# ========== 控制 MQTT 的函数 ==========
def start_mqtt():
    """启动 MQTT 客户端（后台 loop_start）。"""
    global mqtt_client, mqtt_running

    with mqtt_lock:
        if mqtt_running:
            return False, "MQTT 已在运行，无需重复启动。"

        client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
        client.username_pw_set(MQTT_USER, MQTT_PASS)
        client.on_connect = on_connect
        client.on_message = on_message

        try:
            client.connect(MQTT_BROKER, MQTT_PORT, keepalive=60)
        except Exception as e:
            return False, f"连接 MQTT 服务器失败: {e}"

        client.loop_start()
        mqtt_client = client
        mqtt_running = True

    return True, "MQTT 已启动：连接成功后将开始接收数据并写入 test_data。"


def stop_mqtt():
    """停止 MQTT 客户端。"""
    global mqtt_client, mqtt_running

    with mqtt_lock:
        if not mqtt_running or mqtt_client is None:
            return False, "MQTT 当前未运行。"

        try:
            mqtt_client.disconnect()
            mqtt_client.loop_stop()
        except Exception as e:
            print("停止 MQTT 时出错:", e)

        mqtt_client = None
        mqtt_running = False

    return True, "MQTT 已停止，不再接收数据。"


# ========== REST API ==========
@app.route("/api/health", methods=["GET"])
def api_health():
    """前端用来判断后端是否已启动。"""
    return jsonify({"status": "ok"})


@app.route("/api/status", methods=["GET"])
def api_status():
    with mqtt_lock:
        running = mqtt_running
        count = len(messages)
    return jsonify({"running": running, "msg_count": count})


@app.route("/api/start", methods=["POST"])
def api_start():
    ok, msg = start_mqtt()
    return jsonify({"ok": ok, "message": msg})


@app.route("/api/stop", methods=["POST"])
def api_stop():
    ok, msg = stop_mqtt()
    return jsonify({"ok": ok, "message": msg})


@app.route("/api/messages", methods=["GET"])
def api_messages():
    """
    增量拉取消息：
    GET /api/messages?since_id=10
    返回 id > 10 的消息列表。
    """
    try:
        since_id = int(request.args.get("since_id", "0"))
    except ValueError:
        since_id = 0

    with mqtt_lock:
        new_msgs = [m for m in messages if m["id"] > since_id]

    return jsonify(new_msgs)


if __name__ == "__main__":
    print("后端已启动，接口：http://127.0.0.1:5000")
    app.run(host="127.0.0.1", port=5000, debug=False, threaded=True)
