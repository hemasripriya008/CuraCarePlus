import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'settings_page.dart';
import 'upload_page.dart';
// Make sure this import path is correct for your project structure
import 'package:wound_tracker/screens/wound_calculator_page.dart';

// --- DATA MODELS ---

class UserProfile {
  String name;
  DateTime? dob;
  String diabetesType;
  UserProfile({required this.name, this.dob, required this.diabetesType});
}

class Wound {
  final String id;
  String name;
  String type;
  final DateTime startDate;
  List<WoundUpdate> updates;
  List<String> currentTreatment;
  double? initialWoundSize; // Added: To track the initial size for healing calculation

  Wound({
    required this.id,
    required this.name,
    required this.type,
    required this.startDate,
    this.updates = const [],
    this.currentTreatment = const [],
    this.initialWoundSize, // Added to constructor
  });

  WoundUpdate? get latestUpdate {
    if (updates.isEmpty) return null;
    updates.sort((a, b) => b.date.compareTo(a.date)); // Sort to get the most recent
    return updates.first;
  }

  factory Wound.fromFirestore(Map<String, dynamic> data, String documentId) {
    return Wound(
      id: documentId,
      name: data['name'] ?? '',
      type: data['type'] ?? '',
      startDate: (data['startDate'] as Timestamp).toDate(),
      currentTreatment: List<String>.from(data['currentTreatment'] ?? []),
      initialWoundSize: (data['initialWoundSize'] ?? 0.0).toDouble(), // Fetch initial size
      updates: [],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'type': type,
      'startDate': Timestamp.fromDate(startDate),
      'currentTreatment': currentTreatment,
      'initialWoundSize': initialWoundSize, // Store initial size
    };
  }
}

class WoundImage {
  final String imagePath;
  final DateTime uploadedDate;
  WoundImage({required this.imagePath, required this.uploadedDate});

  factory WoundImage.fromFirestore(Map<String, dynamic> data) {
    return WoundImage(
      imagePath: data['imagePath'] ?? '',
      uploadedDate: (data['uploadedDate'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'imagePath': imagePath,
      'uploadedDate': Timestamp.fromDate(uploadedDate),
    };
  }
}

class WoundUpdate {
  final DateTime date;
  double healingPercent; // Now mutable to be calculated
  final double woundSize;
  final int painLevel;
  final String notes;
  List<WoundImage> images;

  WoundUpdate({
    required this.date,
    this.healingPercent = 0.0,
    this.woundSize = 0.0,
    required this.painLevel,
    this.notes = '',
    List<WoundImage>? images,
  }) : this.images = images ?? [];

  factory WoundUpdate.fromFirestore(Map<String, dynamic> data) {
    var imagesFromDb = data['images'] as List<dynamic>? ?? [];
    List<WoundImage> imageList = imagesFromDb
        .map((imageData) =>
            WoundImage.fromFirestore(imageData as Map<String, dynamic>))
        .toList();

    return WoundUpdate(
      date: (data['date'] as Timestamp).toDate(),
      healingPercent: (data['healingPercent'] ?? 0.0).toDouble(),
      woundSize: (data['woundSize'] ?? 0.0).toDouble(),
      painLevel: data['painLevel'] ?? 0,
      notes: data['notes'] ?? '',
      images: imageList,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'date': Timestamp.fromDate(date),
      'healingPercent': healingPercent,
      'woundSize': woundSize,
      'painLevel': painLevel,
      'notes': notes,
      'images': images.map((image) => image.toFirestore()).toList(),
    };
  }
}

// --- DASHBOARD PAGE ---
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  UserProfile? _userProfile;
  List<Wound> _wounds = [];
  int? _selectedWoundIndex;
  bool _isLoading = true;

  // --- NEWLY ADDED TREATMENT DATA ---
  final Map<String, List<String>> _treatmentGuidelines = {
    "Diabetic Ulcer": [
      "Primary Goal: Control blood sugar and **off-load** the wound (remove all pressure).",
      "By Size (Small/Superficial): Managed with advanced dressings (hydrogels, foams) and strict off-loading (e.g., special shoes, boot).",
      "By Size (Large/Deep): Requires surgical **debridement** (cleaning away dead tissue) and often a 'Total Contact Cast' (TCC) to force off-loading.",
      "By Pain (No Pain): This is a **danger sign** (neuropathy). Requires *more* vigilance and strict off-loading.",
      "By Pain (New/Increasing): This is an **alarm bell** for **infection** or **ischemia** (poor blood flow). Requires immediate medical evaluation.",
    ],
    "Cut": [
      "Primary Goal: Stop bleeding, clean the wound, and close it to prevent infection and minimize scarring.",
      "By Size (Small/Superficial): Clean with soap and water, apply antibiotic ointment, and cover with a sterile bandage.",
      "By Size (Large/Deep): Requires medical attention for closure with **stitches (sutures)**, **medical glue**, or **staples**.",
      "By Pain (Expected): Manage with over-the-counter pain relievers.",
      "By Pain (Severe/Throbbing): This is a primary sign of **infection** and requires a doctor's visit.",
    ],
    "Burn": [
      "Primary Goal: Stop the burning process, manage pain, and prevent infection.",
      "By Depth (1st-Degree): Red, dry, no blisters. Treat with cool water, moisturizers (aloe vera).",
      "By Depth (2nd-Degree): Blisters, wet, very pink/red. May require antimicrobial creams (e.g., silver sulfadiazine) and sterile, non-stick dressings. Large 2nd-degree burns need evaluation.",
      "By Depth (3rd-Degree): Leathery, waxy, white, or charred. This is a **medical emergency** requiring hospitalization, IV fluids, and **skin grafts**.",
      "By Pain (1st/2nd-Degree): Often extremely painful. Manage with pain medication.",
      "By Pain (3rd-Degree): Often **painless** at the site because nerves are destroyed. This lack of pain is a sign of severe injury.",
    ],
    "Pressure Sore": [
      "Primary Goal: **Relieve the pressure.** This is the *most important* treatment.",
      "By Stage (Stage 1 - Red Skin): No open wound. Treatment is 100% pressure relief (repositioning) and barrier creams.",
      "By Stage (Stage 2 - Blister/Shallow Sore): Clean with saline and cover with a protective dressing (e.g., **hydrocolloid** or **foam**).",
      "By Stage (Stage 3-4 - Deep Crater): Requires professional care, including **debridement**, **advanced dressings** (like alginates), and potentially surgery.",
      "By Pain (Stage 1-2): Pain is a key symptom. Manage with meds and non-stick dressings.",
      "By Pain (Increasing): A sudden increase in pain, especially with a foul odor, signals **infection**.",
    ],
    "Surgical Incision": [
      "Primary Goal: Prevent infection and monitor for proper healing.",
      "By Closure (Stitches/Staples): Kept clean and dry, then gently washed.",
      "By Closure (Glue/Steri-Strips): Must be kept dry and allowed to fall off on their own.",
      "By Pain (Expected): Pain is managed proactively, often with prescription medication tapered down to over-the-counter meds.",
      "By Pain (Sudden/Sharp/Increasing): This is a major sign of a **post-operative infection** and requires immediate contact with the surgeon.",
    ],
    "Unknown": [
      "Primary Goal: **Diagnosis.** It is unsafe to treat a wound without knowing its cause.",
      "Step 1: Stop any severe bleeding with direct, firm pressure.",
      "Step 2: Gently rinse with clean water or saline.",
      "Step 3: Cover with a clean, dry bandage.",
      "Step 4: **Seek immediate medical evaluation.** A doctor must determine the cause (e.g., injury, bite, vascular issue, etc.).",
    ],
  };
  // --- END OF NEWLY ADDED DATA ---

  @override
  void initState() {
    super.initState();
    _fetchDataFromFirebase();
  }

  Future<void> _fetchDataFromFirebase() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() => _isLoading = false);
        Navigator.pushReplacementNamed(context, '/welcome');
      }
      return;
    }
        print("Fetching data for User ID: ${user.uid}");
    try {
      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final userData = userDoc.data();

      final querySnapshot = await FirebaseFirestore.instance
          .collection('wounds')
          .where('userId', isEqualTo: user.uid)
          .orderBy('startDate', descending: true)
          .get();

      final userWounds = querySnapshot.docs
          .map((doc) => Wound.fromFirestore(doc.data(), doc.id))
          .toList();

      if (mounted) {
        setState(() {
          if (userData != null) {
            _userProfile = UserProfile(
              name: userData['fullName'] ?? user.email ?? "User",
              diabetesType: userData['diabetesType'] ?? "Not set",
              dob: userData['dateOfBirth'] != null
                  ? (userData['dateOfBirth'] as Timestamp).toDate()
                  : null,
            );
          }
          _wounds = userWounds;
          if (_wounds.isNotEmpty) {
            _selectedWoundIndex = 0;
            _fetchWoundUpdates(0); // Fetch updates for the first wound
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Error fetching data: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  double _calculateHealingPercent(double initialSize, double currentSize) {
    if (initialSize <= 0) return 0.0;
    double progress = (initialSize - currentSize) / initialSize;
    return (progress * 100).clamp(0.0, 100.0);
  }

  Future<void> _addNewWound(Wound newWound) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      // Set initialWoundSize from the first update's woundSize
      newWound.initialWoundSize = newWound.updates.isNotEmpty
          ? newWound.updates.first.woundSize
          : 0.0;

      final woundData = newWound.toFirestore();
      woundData['userId'] = user.uid;
      final docRef =
          await FirebaseFirestore.instance.collection('wounds').add(woundData);

      if (newWound.updates.isNotEmpty) {
        // Calculate healingPercent for the initial update
        newWound.updates.first.healingPercent = _calculateHealingPercent(
            newWound.initialWoundSize!, newWound.updates.first.woundSize);
        await docRef
            .collection('updates')
            .add(newWound.updates.first.toFirestore());
      }
      final woundWithId = Wound(
          id: docRef.id,
          name: newWound.name,
          type: newWound.type,
          startDate: newWound.startDate,
          updates: newWound.updates,
          initialWoundSize: newWound.initialWoundSize); // Pass initial size
      if (mounted) {
        setState(() {
          _wounds.insert(0, woundWithId);
          _selectedWoundIndex = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("New wound added successfully!"),
            backgroundColor: Colors.green));
      }
    } catch (e) {
      print("Error adding wound: $e");
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Failed to add wound. Check Firestore rules."),
          backgroundColor: Colors.red));
    }
  }

  Future<void> _deleteWound(int index) async {
    if (index < 0 || index >= _wounds.length) return;
    final woundToDelete = _wounds[index];
    try {
      await FirebaseFirestore.instance
          .collection('wounds')
          .doc(woundToDelete.id)
          .delete();
      if (mounted) {
        setState(() {
          _wounds.removeAt(index);
          if (_selectedWoundIndex == index) {
            _selectedWoundIndex = _wounds.isEmpty ? null : max(0, index - 1);
          } else if (_selectedWoundIndex != null && _selectedWoundIndex! > index) {
            _selectedWoundIndex = _selectedWoundIndex! - 1;
          }
        });
      }
    } catch (e) {
      print("Error deleting wound: $e");
    }
  }

  Future<void> _fetchWoundUpdates(int woundIndex) async {
    if (woundIndex < 0 || woundIndex >= _wounds.length) return;
    final wound = _wounds[woundIndex];
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('wounds')
          .doc(wound.id)
          .collection('updates')
          .orderBy('date', descending: true)
          .get();
      final updates = querySnapshot.docs
          .map((doc) => WoundUpdate.fromFirestore(doc.data()))
          .toList();

      // Recalculate healing percentages based on the wound's initial size
      Future<void> _fetchWoundUpdates(int woundIndex) async {
    if (woundIndex < 0 || woundIndex >= _wounds.length) return;
    final wound = _wounds[woundIndex];
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('wounds')
          .doc(wound.id)
          .collection('updates')
          .orderBy('date', descending: true)
          .get();
      final updates = querySnapshot.docs
          .map((doc) => WoundUpdate.fromFirestore(doc.data()))
          .toList();

      // --- START OF CORRECTION ---

      // 1. Copy the nullable double to a local variable
      final initialSize = wound.initialWoundSize; 

      // 2. Check the local variable instead.
      // This allows Dart to "promote" the type, knowing it's a non-null double
      // inside the 'if' block.
      if (initialSize != null && initialSize > 0) {
        for (var update in updates) {
          
          // 3. Now we can safely use the non-null `initialSize` variable
          update.healingPercent =
              _calculateHealingPercent(initialSize, update.woundSize);
        }
      }
      
      // --- END OF CORRECTION ---

      if (mounted) {
        setState(() {
          _wounds[woundIndex].updates = updates;
        });
      }
    } catch (e) {
      print("Error fetching wound updates: $e");
    }
  }

      if (mounted) {
        setState(() {
          _wounds[woundIndex].updates = updates;
        });
      }
    } catch (e) {
      print("Error fetching wound updates: $e");
    }
  }

  Future<void> _addNewWoundUpdate(WoundUpdate newUpdate) async {
    if (_selectedWoundIndex == null) return;
    final currentWound = _wounds[_selectedWoundIndex!];

    // Calculate healing percent before adding
    if (currentWound.initialWoundSize != null && currentWound.initialWoundSize! > 0) {
      newUpdate.healingPercent = _calculateHealingPercent(
          currentWound.initialWoundSize!, newUpdate.woundSize);
    }

    try {
      await FirebaseFirestore.instance
          .collection('wounds')
          .doc(currentWound.id)
          .collection('updates')
          .add(newUpdate.toFirestore());
      if (mounted) {
        await _fetchWoundUpdates(_selectedWoundIndex!); // Refetch to update UI
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("New update added!"), backgroundColor: Colors.green));
      }
    } catch (e) {
      print("Error adding wound update: $e");
    }
  }

  Future<void> _addImageToWound() async {
    if (_selectedWoundIndex == null) return;

    // Show a loading indicator while navigating to the upload page
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    final String? downloadUrl = await Navigator.push(
        context, MaterialPageRoute(builder: (context) => const UploadPage()));

    // Pop the loading indicator after the UploadPage returns
    if (mounted) {
      Navigator.of(context).pop();
    }

    if (downloadUrl != null && mounted) {
      final currentWound = _wounds[_selectedWoundIndex!];
      final latestUpdate = currentWound.latestUpdate;

      final newImage =
          WoundImage(imagePath: downloadUrl, uploadedDate: DateTime.now());

      // If there's a latest update, add the image to it, otherwise create a new update
      if (latestUpdate != null) {
        // Create a new update with the image and copy existing data
        final updatedUpdate = WoundUpdate(
          date: DateTime.now(), // New date for the new update with image
          painLevel: latestUpdate.painLevel,
          woundSize: latestUpdate.woundSize,
          notes: latestUpdate.notes,
          images: [...latestUpdate.images, newImage], // Add new image
        );
        // Delete the old latest update and add the new one (or just update it if Firestore supports direct array append)
        // For simplicity, we'll add a new one, as previous images are copied.
        // A better approach for many images would be to directly update the image array of the *latest* wound update document.
        await _addNewWoundUpdate(updatedUpdate);
      } else {
        // No previous updates, create a new one with the image
        final newUpdate = WoundUpdate(
          date: DateTime.now(),
          painLevel: 0, // Default pain level if no previous updates
          notes: "Initial image upload.",
          images: [newImage],
          woundSize: currentWound.initialWoundSize ?? 0.0, // Use initial size or 0
        );
        await _addNewWoundUpdate(newUpdate);
      }
      
      // Refresh all wound data to ensure image shows and healing progress is updated
      _fetchDataFromFirebase();
    }
  }

  void _navigateToSettings() async {
    if (_userProfile == null) return;
    final result = await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => SettingsPage(userProfile: _userProfile!)));
    if (result == true) {
      _fetchDataFromFirebase();
    }
  }

  void _showAddWoundDialog() {
    showDialog(
        context: context,
        builder: (context) => AddWoundDialog(onAddWound: _addNewWound));
  }

  void _showDeleteWoundDialog(int index) {
    showDialog(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text("Delete Wound"),
              content: Text(
                  "Are you sure you want to delete '${_wounds[index].name}'?"),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text("Cancel")),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () {
                    _deleteWound(index);
                    Navigator.of(context).pop();
                  },
                  child: const Text("Delete"),
                ),
              ],
            ));
  }

  void _showAddWoundUpdateDialog() {
    showDialog(
        context: context,
        builder: (context) =>
            AddWoundUpdateDialog(onAddUpdate: _addNewWoundUpdate));
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
          appBar: AppBar(title: const Text('Loading Dashboard...')),
          body: const Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: Colors.blueGrey[50],
      appBar: AppBar(
        title: Text('${_userProfile?.name ?? "User"}\'s Dashboard'),
        backgroundColor: const Color(0xFF0D47A1),
        titleTextStyle: const TextStyle(
            color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        actions: [
          IconButton(
              icon: const Icon(Icons.settings_outlined, color: Colors.white),
              onPressed: _navigateToSettings,
              tooltip: 'Settings')
        ],
      ),
      body: Row(
        children: [
          _buildWoundListPanel(),
          const VerticalDivider(width: 1),
          _buildDetailsPanel(),
          const VerticalDivider(width: 1),
          _buildProgressPanel(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddWoundDialog,
        tooltip: 'Add New Wound',
        child: const Icon(Icons.create_new_folder_outlined),
      ),
    );
  }

  Widget _buildWoundListPanel() {
    return Container(
      width: 280,
      color: Colors.white,
      child: Column(children: [
        Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text("All Wounds (${_wounds.length})",
                style: Theme.of(context).textTheme.titleLarge)),
        const Divider(height: 1),
        Expanded(
          child: _wounds.isEmpty
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text("No wounds found. Add one.",
                          textAlign: TextAlign.center)))
              : ListView.builder(
                  itemCount: _wounds.length,
                  itemBuilder: (context, index) {
                    final wound = _wounds[index];
                    return ListTile(
                      title: Text(wound.name,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(wound.latestUpdate != null
                          ? "Last Update: ${DateFormat.yMMMd().format(wound.latestUpdate!.date)}"
                          : "No updates yet"),
                      selected: _selectedWoundIndex == index,
                      selectedTileColor: Colors.blue.withOpacity(0.1),
                      onTap: () {
                        setState(() => _selectedWoundIndex = index);
                        _fetchWoundUpdates(index);
                      },
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline,
                            color: Colors.red.shade400),
                        onPressed: () => _showDeleteWoundDialog(index),
                        tooltip: 'Delete Wound',
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }

  Widget _buildDetailsPanel() {
    if (_selectedWoundIndex == null || _wounds.isEmpty)
      return const Expanded(child: Center(child: Text("Select or create a wound")));
    final wound = _wounds[_selectedWoundIndex!];
    final latestUpdate = wound.latestUpdate;
    return Expanded(
        flex: 2,
        child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(wound.name,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildImageGallery(latestUpdate),
              const SizedBox(height: 16),
              _buildInfoRow('Wound Type:', wound.type),
              // Display initial wound size
              _buildInfoRow('Initial Size:',
                  '${wound.initialWoundSize?.toStringAsFixed(1) ?? 'N/A'} cm'),
              _buildInfoRow('Pain Level:', '${latestUpdate?.painLevel ?? 'N/A'} / 10'),
              _buildInfoRow('Current Size:', '${latestUpdate?.woundSize.toStringAsFixed(1) ?? 'N/A'} cm'),
              _buildInfoRow('Notes:', latestUpdate?.notes ?? 'No notes available.'),
            ])));
  }

  Widget _buildImageGallery(WoundUpdate? latestUpdate) {
    if (latestUpdate == null) {
      return Container(
        height: 320,
        decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12)),
        child: Center(
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text("No updates available for this wound."),
          const SizedBox(height: 16),
          ElevatedButton.icon(
              onPressed: _showAddWoundUpdateDialog,
              icon: const Icon(Icons.post_add_outlined),
              label: const Text("Add First Update"))
        ])),
      );
    }
    return Column(children: [
      latestUpdate.images.isNotEmpty
          ? SizedBox(
              height: 250,
              child: PageView.builder(
                  itemCount: latestUpdate.images.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(latestUpdate.images[index].imagePath,
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) =>
                                const Center(child: Icon(Icons.error))),
                      ),
                    );
                  }))
          : Container(
              height: 250,
              decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12)),
              child: const Center(child: Text("No images for this update yet."))),
      const SizedBox(height: 8),
      if (latestUpdate.images.isNotEmpty)
        Text(
            "Showing ${latestUpdate.images.length} image(s) from ${DateFormat.yMMMd().format(latestUpdate.date)}"),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        ElevatedButton.icon(
            onPressed: _showAddWoundUpdateDialog,
            icon: const Icon(Icons.post_add_outlined),
            label: const Text("Add New Update")),
        const SizedBox(width: 16),
        OutlinedButton.icon(
            onPressed: _addImageToWound,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text("Add Image")),
      ])
    ]);
  }

  Widget _buildProgressPanel() {
    if (_selectedWoundIndex == null || _wounds.isEmpty)
      return Expanded(child: Container());
    final wound = _wounds[_selectedWoundIndex!];
    return Expanded(
        flex: 2,
        child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              _buildHealingProgressCircle(wound),
              const SizedBox(height: 24),
              _buildChartCard('Pain Level Over Time', _buildPainChart(wound)),
              const SizedBox(height: 16),
              _buildChartCard(
                  'Wound Size Over Time (cm)', _buildHealingChart(wound)),
              const SizedBox(height: 16),
              _buildTreatmentCard(wound), // MODIFIED WIDGET
              const SizedBox(height: 16),
              _buildAiCalculatorCard(),
            ])));
  }

  Widget _buildInfoRow(String title, String value) {
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 16)),
        ]));
  }

  Widget _buildHealingProgressCircle(Wound wound) {
    final progress = wound.latestUpdate?.healingPercent ?? 0.0;
    return Column(children: [
      Text("Healing Progress", style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 16),
      SizedBox(
          height: 150,
          width: 150,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
                value: progress / 100,
                strokeWidth: 12,
                backgroundColor: Colors.grey.shade300,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Colors.green)),
            Center(
                child: Text('${progress.toInt()}%\nHealed',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold))),
          ])),
    ]);
  }
  
  Widget _buildAiCalculatorCard() {
    return Card(
      color: Colors.blue.shade50,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'AI Wound Analysis',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
                'Use the AI model to automatically calculate wound area from an image.'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const WoundCalculatorPage()),
                );
              },
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Launch AI Calculator'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartCard(String title, Widget chart) {
    return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
            padding: const EdgeInsets.all(16.0),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              SizedBox(height: 200, child: chart),
            ])));
  }

  // --- WIDGET MODIFIED TO INCLUDE GENERAL GUIDELINES ---
  Widget _buildTreatmentCard(Wound wound) {
    // Get the general guidelines for the selected wound type
    // Fallback to "Unknown" if the type isn't in the map for any reason
    final guidelines =
        _treatmentGuidelines[wound.type] ?? _treatmentGuidelines["Unknown"]!;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Section 1: User's specific treatments (from your original code)
          const Text('My Current Treatment',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (wound.currentTreatment.isEmpty)
            const Text("Please follow the below guidelines for your current treatment.")
          else
            ...wound.currentTreatment.asMap().entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: Text('${entry.key + 1}. ${entry.value}'),
              ),
            ),

          // Spacer and Divider
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),

          // Section 2: General Guidelines (newly added)
          Text('General Guidelines for ${wound.type}',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),

          // Display each guideline.
          // We use RichText to find and bold text within asterisks (*text*)
          ...guidelines.map((line) {
            List<TextSpan> spans = [];
            line.split('**').asMap().forEach((index, segment) {
              if (index.isOdd) {
                // Text inside **
                spans.add(TextSpan(
                    text: segment,
                    style: const TextStyle(fontWeight: FontWeight.bold)));
              } else {
                // Regular text
                spans.add(TextSpan(text: segment));
              }
            });

            return Padding(
              padding: const EdgeInsets.only(left: 8.0, bottom: 6.0),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                  children: [
                    const TextSpan(text: '\u2022 '), // Bullet point
                    ...spans,
                  ],
                ),
              ),
            );
          }).toList(),
        ]),
      ),
    );
  }

  Widget _buildHealingChart(Wound wound) {
    if (wound.updates.isEmpty)
      return const Center(child: Text("No size data available."));
    final sortedUpdates = List<WoundUpdate>.from(wound.updates)
      ..sort((a, b) => a.date.compareTo(b.date));
    return LineChart(LineChartData(
      gridData: const FlGridData(show: true),
      titlesData: FlTitlesData(
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (value, meta) {
                    final date =
                        DateTime.fromMillisecondsSinceEpoch(value.toInt());
                    return SideTitleWidget(
                        axisSide: meta.axisSide,
                        space: 4,
                        child: Text(DateFormat('d MMM').format(date),
                            style: const TextStyle(fontSize: 10)));
                  }))),
      lineBarsData: [
        LineChartBarData(
          spots: sortedUpdates
              .map((update) => FlSpot(
                  update.date.millisecondsSinceEpoch.toDouble(),
                  update.woundSize))
              .toList(),
          isCurved: true,
          color: Colors.blue,
          barWidth: 4,
          belowBarData: BarAreaData(show: true, color: Colors.blue.withOpacity(0.3)),
        ),
      ],
    ));
  }

  Widget _buildPainChart(Wound wound) {
    if (wound.updates.isEmpty)
      return const Center(child: Text("No pain data available."));
    final sortedUpdates = List<WoundUpdate>.from(wound.updates)
      ..sort((a, b) => a.date.compareTo(b.date));
    Color getPainColor(int painLevel) {
      if (painLevel > 7) return Colors.red;
      if (painLevel > 4) return Colors.orange;
      return Colors.green;
    }

    return BarChart(BarChartData(
      alignment: BarChartAlignment.spaceAround,
      maxY: 10,
      barTouchData: BarTouchData(enabled: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 28, interval: 2)),
        bottomTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                getTitlesWidget: (value, meta) {
                  final date =
                      DateTime.fromMillisecondsSinceEpoch(value.toInt());
                  return SideTitleWidget(
                      axisSide: meta.axisSide,
                      space: 4,
                      child: Text(DateFormat('d MMM').format(date),
                          style: const TextStyle(fontSize: 10)));
                })),
      ),
      barGroups: sortedUpdates.map((update) {
        return BarChartGroupData(
            x: update.date.millisecondsSinceEpoch,
            barRods: [
              BarChartRodData(
                  toY: update.painLevel.toDouble(),
                  color: getPainColor(update.painLevel),
                  width: 15,
                  borderRadius: BorderRadius.circular(4))
            ]);
      }).toList(),
    ));
  }
}

// --- ADD WOUND DIALOG ---
class AddWoundDialog extends StatefulWidget {
  final Function(Wound) onAddWound;
  const AddWoundDialog({super.key, required this.onAddWound});
  @override
  State<AddWoundDialog> createState() => _AddWoundDialogState();
}

class _AddWoundDialogState extends State<AddWoundDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  String? _selectedWoundType;
  double _initialPainLevel = 5.0;
  final _initialWoundSizeController = TextEditingController(); // Added for initial size
  final List<String> _woundTypeOptions = [
    "Diabetic Ulcer",
    "Cut",
    "Burn",
    "Pressure Sore",
    "Surgical Incision",
    "Unknown"
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _initialWoundSizeController.dispose(); // Dispose controller
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final double initialSize = double.tryParse(_initialWoundSizeController.text) ?? 0.0;

      final initialUpdate = WoundUpdate(
          date: DateTime.now(),
          painLevel: _initialPainLevel.toInt(),
          woundSize: initialSize, // Use the provided initial size
          notes: "Initial report.");

      final newWound = Wound(
        id: '',
        name: _nameController.text,
        type: _selectedWoundType ?? "Unknown",
        startDate: DateTime.now(),
        updates: [initialUpdate],
        initialWoundSize: initialSize, // Set initial wound size here
      );
      widget.onAddWound(newWound);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Add New Wound"),
      content: Form(
          key: _formKey,
          child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                        labelText: "Wound Name (e.g., Right Heel)"),
                    validator: (v) => v!.isEmpty ? "Please enter a name" : null),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedWoundType,
                  items: _woundTypeOptions
                      .map((v) => DropdownMenuItem<String>(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedWoundType = v),
                  decoration: const InputDecoration(
                      labelText: 'Wound Type', border: OutlineInputBorder()),
                  validator: (v) => v == null ? "Please select a type" : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _initialWoundSizeController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Initial Wound Size (cm)',
                    hintText: 'e.g., 5.2',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Please enter initial size';
                    if (double.tryParse(v) == null) return 'Enter a valid number';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                Text("Initial Pain Level: ${_initialPainLevel.toInt()}/10"),
                Slider(
                    value: _initialPainLevel,
                    min: 0,
                    max: 10,
                    divisions: 10,
                    label: _initialPainLevel.round().toString(),
                    onChanged: (value) => setState(() => _initialPainLevel = value)),
              ]))),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        FilledButton(onPressed: _submit, child: const Text("Add Wound")),
      ],
    );
  }
}

// --- ADD WOUND UPDATE DIALOG ---
class AddWoundUpdateDialog extends StatefulWidget {
  final Function(WoundUpdate) onAddUpdate;
  const AddWoundUpdateDialog({super.key, required this.onAddUpdate});

  @override
  State<AddWoundUpdateDialog> createState() => _AddWoundUpdateDialogState();
}

class _AddWoundUpdateDialogState extends State<AddWoundUpdateDialog> {
  double _painLevel = 5.0;
  final _sizeController = TextEditingController();

  @override
  void dispose() {
    _sizeController.dispose();
    super.dispose();
  }

  void _submit() {
    final newUpdate = WoundUpdate(
      date: DateTime.now(),
      painLevel: _painLevel.toInt(),
      woundSize: double.tryParse(_sizeController.text) ?? 0.0,
      // healingPercent will be calculated in _addNewWoundUpdate
    );
    widget.onAddUpdate(newUpdate);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Add Wound Update"),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            controller: _sizeController,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Actual Wound Size (e.g., 5.2)',
              helperText: 'Measure with a ruler (in cm)',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Please enter current size';
              if (double.tryParse(v) == null) return 'Enter a valid number';
              return null;
            },
          ),
          const SizedBox(height: 20),
          Text("Current Pain Level: ${_painLevel.toInt()}/10",
              style: Theme.of(context).textTheme.titleMedium),
          Slider(
              value: _painLevel,
              min: 0,
              max: 10,
              divisions: 10,
              label: _painLevel.round().toString(),
              onChanged: (v) => setState(() => _painLevel = v)),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        FilledButton(onPressed: _submit, child: const Text("Save Update")),
      ],
    );
  }
}