import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:convert'; // Required for jsonDecode

class WoundCalculatorPage extends StatefulWidget {
  const WoundCalculatorPage({super.key});

  @override
  State<WoundCalculatorPage> createState() => _WoundCalculatorPageState();
}

class _WoundCalculatorPageState extends State<WoundCalculatorPage> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _imageBytes; // For displaying the image in the browser
  XFile? _imageFile;      // The actual file to be sent

  int _woundArea = 0;
  bool _isProcessing = false;
  String _statusMessage = 'Please select an image to analyze.';

  Future<void> _calculateArea() async {
    if (_imageFile == null) {
      setState(() {
        _statusMessage = 'Please select a file first!';
      });
      return;
    }

    setState(() {
      _isProcessing = true;
      _statusMessage = 'Calculating...';
    });

    try {
      // Prepare the request to send to the Python server
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('http://127.0.0.1:5000/api/predict'),
      );

      // --- THIS IS THE CORRECTED SECTION FOR WEB COMPATIBILITY ---
      // Read the file's data as bytes, which works in the browser
      final fileBytes = await _imageFile!.readAsBytes();

      // Attach the file's bytes to the request
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: _imageFile!.name, // It's good practice to include the filename
        )
      );
      // --- END OF CORRECTED SECTION ---

      // Send the request and wait for the response
      final response = await request.send();

      // Handle the response from the server
      if (response.statusCode == 200) {
        final responseData = await http.Response.fromStream(response);
        final result = jsonDecode(responseData.body);

        setState(() {
          if (result['success'] == true) {
            _woundArea = result['wound_area_pixels'];
            _statusMessage = 'Calculation complete!';
          } else {
            _statusMessage = 'Error: ${result['error']}';
          }
        });
      } else {
        setState(() {
          _statusMessage = 'Error: Server returned status code ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: Could not connect to the server. Is it running?';
      });
      print(e); // For debugging
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  // This function lets the user pick an image
  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final bytes = await image.readAsBytes();
      setState(() {
        _imageFile = image;
        _imageBytes = bytes;
        _woundArea = 0; // Reset the area
        _statusMessage = 'Image selected. Ready to calculate.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Wound Calculator')),
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  height: 250,
                  width: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color.fromARGB(255, 14, 69, 189)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _imageBytes == null
                      ? const Center(child: Text('No Image Selected'))
                      : Image.memory(_imageBytes!, fit: BoxFit.cover),
                ),
                const SizedBox(height: 20),
                Text(_statusMessage),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _pickImage,
                  child: const Text('Pick Image'),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: (_imageFile == null || _isProcessing) ? null : _calculateArea,
                  child: _isProcessing
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Calculate Area'),
                ),
                const SizedBox(height: 30),
                if (_woundArea > 0)
                  Text(
                    'Calculated Wound Area: $_woundArea pixels',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}