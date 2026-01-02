import 'package:flutter/material.dart';

class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Terms and Conditions'),
        // The back button will appear here automatically
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20.0, 20.0, 20.0, 10.0),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTitle('Privacy and Data Usage'),
                    _buildListItem('Your personal information will be kept secure and confidential.'),
                    _buildListItem('We respect your privacy and will not share your identifiable data with third parties without your explicit consent.'),
                    _buildListItem('By using this application, you agree that we may use anonymized, aggregated data to analyze usage patterns and improve our services. This data will be stripped of all personal identifiers.'),
                    const SizedBox(height: 24),

                    _buildSectionTitle('Medical Disclaimer of Accuracy'),
                    _buildContent(
                        'The features within this application, including but not limited to healing predictions, wound size estimations, and any form of automated analysis, are provided as APPROXIMATIONS FOR INFORMATIONAL PURPOSES ONLY.'
                    ),
                    const SizedBox(height: 12),
                    _buildContent(
                        'These calculations are not a substitute for professional medical advice, diagnosis, or treatment. The developers of this app are not responsible for any inaccuracies, and you should not rely solely on this information for making critical health decisions.'
                    ),
                    const SizedBox(height: 24),
                    
                    _buildSectionTitle('No Medical Advice'),
                     _buildContent(
                        'Always seek the advice of your physician or another qualified health provider with any questions you may have regarding a medical condition. Never disregard professional medical advice or delay in seeking it because of something you have tracked or read on this application. Reliance on any information provided by this application is done SOLELY AT YOUR OWN RISK.'
                    ),
                     const SizedBox(height: 24),

                    _buildContent(
                      'By creating an account, you confirm that you have read, understood, and agree to these policies.'
                    )
                  ],
                ),
              ),
            ),
            
            // --- THIS IS THE ADDED BACK BUTTON ---
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50), // Make it wide
              ),
              onPressed: () {
                // This command closes the page and goes back
                Navigator.of(context).pop();
              },
              child: const Text('Close', style: TextStyle(fontSize: 18)),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  // Helper widget for section titles to keep the code clean
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
      ),
    );
  }

  // Helper widget for list items
  Widget _buildListItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 8.0, bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 16, color: Colors.black54)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 16, color: Colors.black54, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // Helper widget for paragraph content
  Widget _buildContent(String text) {
     return Text(
      text,
      style: const TextStyle(fontSize: 16, color: Colors.black54, height: 1.4),
    );
  }
}