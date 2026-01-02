import tensorflow as tf
import numpy as np
# 'send_from_directory' is needed to serve your Flutter files
from flask import Flask, request, jsonify, send_from_directory
from flask_cors import CORS
from PIL import Image
import io
import os

# Tell Flask where to find the Flutter web build files
app = Flask(__name__, static_folder='static')
CORS(app)

# --- Load the TFLite model ---
try:
    interpreter = tf.lite.Interpreter(model_path='wound_model.tflite')
    interpreter.allocate_tensors()
    input_details = interpreter.get_input_details()
    output_details = interpreter.get_output_details()
except Exception as e:
    print(f"Error loading model: {e}")
    exit()

# --- API Rule for AI prediction ---
@app.route('/api/predict', methods=['POST'])
def predict():
    if 'file' not in request.files:
        return jsonify({'error': 'No file part'}), 400
    file = request.files['file']
    if not file:
        return jsonify({'error': 'No selected file'}), 400
    try:
        image_bytes = file.read()
        img = Image.open(io.BytesIO(image_bytes)).convert("RGB")
        # Get model input size dynamically
        _, height, width, _ = input_details[0]['shape']
        img_resized = img.resize((width, height))
        img_array = np.array(img_resized, dtype=np.float32) / 255.0
        img_input = np.expand_dims(img_array, 0)

        interpreter.set_tensor(input_details[0]['index'], img_input)
        interpreter.invoke()
        prediction = interpreter.get_tensor(output_details[0]['index'])

        # --- START OF NEW DIAGNOSTIC CODE ---
        print(f"Model prediction shape: {prediction.shape}")
        print(f"Min prediction value: {np.min(prediction)}")
        print(f"Max prediction value: {np.max(prediction)}")
        # --- END OF NEW DIAGNOSTIC CODE ---

        predicted_mask = (prediction[0] > 0.3).astype(np.uint8)
        wound_pixel_area = int(np.sum(predicted_mask))

        return jsonify({'success': True, 'wound_area_pixels': wound_pixel_area})
    except Exception as e:
        return jsonify({'error': str(e)}), 500

# --- Rule to serve the main index.html of your Flutter App ---
@app.route('/', defaults={'path': ''})
@app.route('/<path:path>')
def serve(path):
    if path != "" and os.path.exists(app.static_folder + '/' + path):
        return send_from_directory(app.static_folder, path)
    else:
        return send_from_directory(app.static_folder, 'index.html')

if __name__ == '__main__':
    print("AI Wound Analysis server is running.")
    print("Open your browser and navigate to http://127.0.0.1:5000")
    print(f"Flask is looking for static files in: {os.path.abspath(app.static_folder)}") 
    app.run(host='0.0.0.0', port=5000)