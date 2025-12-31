// screens/apply_verification_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart'; // ADD THIS IMPORT
import 'package:file_picker/file_picker.dart';
import '../services/verification_service.dart';

class ApplyVerificationScreen extends StatefulWidget {
  const ApplyVerificationScreen({Key? key}) : super(key: key);

  @override
  State<ApplyVerificationScreen> createState() => _ApplyVerificationScreenState();
}

class _ApplyVerificationScreenState extends State<ApplyVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  // REMOVE THIS LINE: final _verificationService = VerificationService();
  final _fullNameController = TextEditingController();
  final _reasonController = TextEditingController();
  final _websiteController = TextEditingController();
  final _socialLinksController = TextEditingController();
  
  String _selectedCategory = 'celebrity';
  File? _identityDocument;
  File? _proofDocument;
  bool _isSubmitting = false;

  final List<Map<String, String>> _categories = [
    {'value': 'celebrity', 'label': 'Celebrity / Public Figure', 'icon': '⭐'},
    {'value': 'brand', 'label': 'Brand / Business', 'icon': '🏢'},
    {'value': 'journalist', 'label': 'Journalist / Media', 'icon': '📰'},
    {'value': 'government', 'label': 'Government Official', 'icon': '🏛️'},
    {'value': 'organization', 'label': 'Organization / NGO', 'icon': '🤝'},
    {'value': 'other', 'label': 'Other', 'icon': '📋'},
  ];

  Future<void> _pickIdentityDocument() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (result != null && result.files.single.path != null) {
        setState(() {
          _identityDocument = File(result.files.single.path!);
        });
        print('✅ Identity document selected: ${_identityDocument!.path}');
      }
    } catch (e) {
      print('❌ Error picking identity document: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking file: $e')),
        );
      }
    }
  }

  Future<void> _pickProofDocument() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (result != null && result.files.single.path != null) {
        setState(() {
          _proofDocument = File(result.files.single.path!);
        });
        print('✅ Proof document selected: ${_proofDocument!.path}');
      }
    } catch (e) {
      print('❌ Error picking proof document: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking file: $e')),
        );
      }
    }
  }

  Future<void> _submitApplication() async {
    print('🔄 Submit button pressed');
    
    if (!_formKey.currentState!.validate()) {
      print('❌ Form validation failed');
      return;
    }

    if (_identityDocument == null) {
      print('❌ Identity document missing');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload identity document'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    print('✅ Form validation passed');
    print('📝 Full Name: ${_fullNameController.text}');
    print('📝 Category: $_selectedCategory');
    print('📝 Reason length: ${_reasonController.text.length}');

    setState(() {
      _isSubmitting = true;
    });

    try {
      // USE PROVIDER INSTEAD OF LOCAL INSTANCE
      final verificationService = Provider.of<VerificationService>(context, listen: false);
      
      print('🔄 Calling verification service...');
      
      final result = await verificationService.applyForVerification(
        fullName: _fullNameController.text,
        category: _selectedCategory,
        reason: _reasonController.text,
        identityDocument: _identityDocument,
        proofDocument: _proofDocument,
        websiteUrl: _websiteController.text.isEmpty ? null : _websiteController.text,
        socialMediaLinks: _socialLinksController.text.isEmpty ? null : _socialLinksController.text,
      );

      print('✅ Application submitted successfully');
      print('📥 Result: $result');

      if (mounted) {
        if (result['status'] == 'success') {
          Navigator.pop(context, true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Verification application submitted successfully!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          throw Exception(result['message'] ?? 'Failed to submit application');
        }
      }
    } catch (e) {
      print('❌ Error submitting application: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Apply for Verification'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue.shade600, Colors.blue.shade400],
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.verified,
                        size: 48,
                        color: Colors.blue.shade600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Get Verified',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Stand out with the verified badge',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Info Box
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue.shade700),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Verification helps users identify authentic accounts. Please provide accurate information.',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.blue.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Full Name
                    const Text(
                      'Full Name',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _fullNameController,
                      decoration: InputDecoration(
                        hintText: 'Enter your full legal name',
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your full name';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 20),

                    // Category
                    const Text(
                      'Account Category',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        children: _categories.map((category) {
                          return RadioListTile<String>(
                            title: Row(
                              children: [
                                Text(
                                  category['icon']!,
                                  style: const TextStyle(fontSize: 20),
                                ),
                                const SizedBox(width: 12),
                                Text(category['label']!),
                              ],
                            ),
                            value: category['value']!,
                            groupValue: _selectedCategory,
                            onChanged: (value) {
                              setState(() {
                                _selectedCategory = value!;
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Reason
                    const Text(
                      'Why should you be verified?',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _reasonController,
                      maxLines: 5,
                      maxLength: 1000,
                      decoration: InputDecoration(
                        hintText: 'Explain why your account should be verified (min 50 characters)',
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please provide a reason';
                        }
                        if (value.length < 50) {
                          return 'Reason must be at least 50 characters';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 20),

                    // Identity Document (Required)
                    const Text(
                      'Identity Document *',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildDocumentUpload(
                      label: 'Upload ID, Passport, or Driver\'s License',
                      file: _identityDocument,
                      onTap: _pickIdentityDocument,
                      isRequired: true,
                    ),

                    const SizedBox(height: 20),

                    // Proof Document (Optional)
                    const Text(
                      'Proof of Notability (Optional)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildDocumentUpload(
                      label: 'News articles, press releases, etc.',
                      file: _proofDocument,
                      onTap: _pickProofDocument,
                      isRequired: false,
                    ),

                    const SizedBox(height: 20),

                    // Website (Optional)
                    const Text(
                      'Website (Optional)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _websiteController,
                      decoration: InputDecoration(
                        hintText: 'https://example.com',
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Social Media Links (Optional)
                    const Text(
                      'Other Social Media Links (Optional)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _socialLinksController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Twitter, Instagram, LinkedIn, etc.\n(one per line)',
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _submitApplication,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade600,
                          disabledBackgroundColor: Colors.grey.shade400,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Submit Application',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Note
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Your application will be reviewed by our team. This usually takes 3-5 business days.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentUpload({
    required String label,
    required File? file,
    required VoidCallback onTap,
    required bool isRequired,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: file != null ? Colors.green : Colors.grey.shade300,
            width: file != null ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              file != null ? Icons.check_circle : Icons.cloud_upload_outlined,
              size: 48,
              color: file != null ? Colors.green : Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              file != null ? 'Document uploaded' : label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: file != null ? Colors.green : Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            if (file != null) ...[
              const SizedBox(height: 8),
              Text(
                file.path.split('/').last,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'PDF, JPG, PNG (Max 5MB)',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _reasonController.dispose();
    _websiteController.dispose();
    _socialLinksController.dispose();
    super.dispose();
  }
}