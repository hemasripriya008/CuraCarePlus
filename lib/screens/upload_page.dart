import 'dart:typed_data'; // This is important for web
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Import FirebaseAuth

class UploadPage extends StatefulWidget {
  const UploadPage({super.key});

  @override
  State<UploadPage> createState() => _UploadPageState();
}

class _UploadPageState extends State<UploadPage> {
  Uint8List? _imageBytes; // Use Uint8List for web-compatible image data
  bool _isLoading = false;
  final picker = ImagePicker();

  Future<void> _pickAndUploadImage() async {
    setState(() {
      _isLoading = true;
    });

    // 1. Pick the image
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile == null) {
      setState(() { _isLoading = false; });
      return;
    }

    // 2. Read the image data as bytes (web-friendly)
    final bytes = await pickedFile.readAsBytes();
    setState(() {
      _imageBytes = bytes;
    });

    // 3. Upload the image data to Firebase
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) throw Exception("User is not logged in!");

      final String fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final Reference storageRef = FirebaseStorage.instance.ref().child('wound_images/$userId/$fileName');
      
      // Use putData to upload bytes (web-friendly)
      final UploadTask uploadTask = storageRef.putData(bytes);
      
      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(content: Text("Image uploaded successfully ✅"), backgroundColor: Colors.green),
        );
        // Send the downloadUrl back to the dashboard page
        Navigator.of(context).pop(downloadUrl);
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text("Failed to upload image: ${e.message}"), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
       if (mounted) {
         setState(() { _isLoading = false; });
       }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Upload New Image"),
        backgroundColor: Colors.blueAccent,
        titleTextStyle: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // This box will show the picture you picked
            Container(
              height: 250,
              width: 250,
              decoration: BoxDecoration(border: Border.all(color: Colors.grey)),
              child: _imageBytes == null
                  ? const Center(child: Text('No Image Selected'))
                  // Use Image.memory for web
                  : Image.memory(_imageBytes!, fit: BoxFit.contain), 
            ),
            const SizedBox(height: 30),

            // If it's loading, show a circle. Otherwise, show the button.
            if (_isLoading)
              const CircularProgressIndicator()
            else
              ElevatedButton(
                onPressed: _pickAndUploadImage,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                ),
                child: const Text('Select and Upload Photo', style: TextStyle(fontSize: 16)),
              ),
          ],
        ),
      ),
    );
  }
}