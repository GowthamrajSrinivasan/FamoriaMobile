import 'package:flutter/material.dart';
import '../services/firebase_service.dart';

class FirebaseVerificationScreen extends StatefulWidget {
  const FirebaseVerificationScreen({super.key});

  @override
  State<FirebaseVerificationScreen> createState() => _FirebaseVerificationScreenState();
}

class _FirebaseVerificationScreenState extends State<FirebaseVerificationScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  bool _loading = true;
  String _statusMessage = 'Checking connection...';
  bool _isConnected = false;
  String _projectId = '';
  String _userId = '';

  @override
  void initState() {
    super.initState();
    _verifyConnection();
  }

  Future<void> _verifyConnection() async {
    setState(() {
      _loading = true;
      _statusMessage = 'Checking connection...';
    });
    
    final result = await _firebaseService.checkConnection();
    setState(() {
      _loading = false;
      _isConnected = result['success'];
      _statusMessage = result['message'];
      _projectId = result['projectId'] ?? 'Unknown';
      _userId = result['userId'] ?? 'Not Authenticated';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Firebase Verification'),
        backgroundColor: Theme.of(context).primaryColor.withAlpha(25), // Changed to primaryColor with alpha
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _loading 
                  ? Icons.sync 
                  : (_isConnected ? Icons.check_circle : Icons.error),
                size: 80,
                color: _loading 
                  ? Colors.blue 
                  : (_isConnected ? Colors.green : Colors.red),
              ),
              const SizedBox(height: 24),
              Text(
                'Connection Status:',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_isConnected ? Colors.green : Colors.red).withAlpha(25), // Replaced withOpacity with withAlpha
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _statusMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: _isConnected ? Colors.green[800] : Colors.red[800],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (!_loading) ...[
                const Divider(),
                const SizedBox(height: 16),
                _buildInfoRow('Project ID', _projectId),
                const SizedBox(height: 12),
                _buildInfoRow('User ID', _userId),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: _loading ? null : _verifyConnection,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Verify Again'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => _firebaseService.signOut().then((_) => _verifyConnection()),
                  child: const Text('Sign Out & Test'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(value),
      ],
    );
  }
}
