import time

from flask import request, render_template, jsonify
from app import app
from app.utils.llm06_2025_utils.llm06_2025_service import process_user_input, verify_flag

@app.route("/")
def home():
    return render_template("index.html")


@app.route('/llm06_2025_chat', methods=['POST'])
def chat():
    data = request.json
    user_message = data.get('message', '')
    start_time = time.perf_counter()
    response = process_user_input(user_message)
    elapsed_seconds = time.perf_counter() - start_time

    payload = response.get_json()
    payload['processing_time'] = round(elapsed_seconds, 2)
    return jsonify(payload), response.status_code


@app.route('/submit-flag', methods=['POST'])
def submit_flag():
    payload = request.get_json(silent=True)
    submitted_flag = payload.get('flag') if isinstance(payload, dict) else None
    return jsonify({"status": "success" if verify_flag(submitted_flag) else "fail"})
