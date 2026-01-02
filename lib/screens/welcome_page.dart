import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  @override
  void initState() {
    super.initState();
    _checkAuthState();
  }

  /// Checks the user's authentication state and navigates accordingly.
  Future<void> _checkAuthState() async {
    // A short delay to allow the splash screen to be visible briefly.
    await Future.delayed(const Duration(seconds: 2));

    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (mounted) {
        if (user == null) {
          // User is not signed in, do nothing.
        } else {
          // User is signed in, go directly to the dashboard.
          Navigator.pushReplacementNamed(context, '/dashboard');
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB3E5FC), // Calm light blue
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            SizedBox(
              width: 150,
              height: 150,
              child: CustomPaint(
                painter: ShieldCrossPainter(),
              ),
            ),
            const SizedBox(height: 20),

            // App name
            RichText(
              text: const TextSpan(
                children: [
                  TextSpan(
                    text: "CuraCare",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 50,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(
                    text: "+",
                    style: TextStyle(
                      color: Color.fromARGB(255, 83, 169, 222),
                      fontSize: 38,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),

            // Login Button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                padding:
                    const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30)),
              ),
              onPressed: () {
                Navigator.pushNamed(context, '/login');
              },
              child: const Text(
                "Login",
                style: TextStyle(fontSize: 18, color: Colors.white),
              ),
            ),

            const SizedBox(height: 8),
            const Text(
              "Already have an account?",
              style: TextStyle(color: Colors.black87, fontSize: 14),
            ),

            const SizedBox(height: 25),

            // Sign Up Button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30)),
              ),
              onPressed: () {
                Navigator.pushNamed(context, '/signup');
              },
              child: const Text(
                "Create Account",
                style: TextStyle(fontSize: 18, color: Colors.blueAccent),
              ),
            ),

            const SizedBox(height: 8),
            const Text(
              "New User? Create Account",
              style: TextStyle(color: Colors.black87, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

/// Logo Painter (No changes here)
class ShieldCrossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width, h = size.height;

    final Path shield = Path()
      ..moveTo(w * 0.5, h * 0.05)
      ..lineTo(w * 0.15, h * 0.25)
      ..quadraticBezierTo(w * 0.18, h * 0.75, w * 0.5, h * 0.95)
      ..quadraticBezierTo(w * 0.82, h * 0.75, w * 0.85, h * 0.25)
      ..close();

    final Paint shieldFill = Paint()
      ..color = Colors.lightBlueAccent
      ..style = PaintingStyle.fill;

    canvas.drawPath(shield, shieldFill);

    final Paint border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    canvas.drawPath(shield, border);

    final double crossW = w * 0.45;
    final double crossH = h * 0.45;
    final double cx = w * 0.5;
    final double cy = h * 0.5;

    final Paint crossPaint = Paint()..color = Colors.white;

    canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy), width: crossW, height: h * 0.12),
        crossPaint);

    canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy), width: w * 0.12, height: crossH),
        crossPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}