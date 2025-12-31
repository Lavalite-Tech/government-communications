// screens/settings_screen.dart
import 'dart:io';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/user_service.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _surnameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _currentPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  File? _profileImage;
  File? _coverImage;
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;
  bool _isPasswordLoading = false;
  String? _selectedGender;
  String? _selectedAge;
  bool _isInitialized = false;

  final UserService _userService = UserService();

  // Define valid dropdown values
  static const List<String> validGenders = ['male', 'female', 'other'];
  static const int minAge = 13;
  static const int maxAge = 112;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic));
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUserData();
      _animationController.forward();
    });
  }

  void _loadUserData() {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final user = auth.user;
      
      print('DEBUG: Loading user data: $user');
      
      if (user != null) {
        setState(() {
          _nameController.text = user['name']?.toString() ?? '';
          _surnameController.text = user['surname']?.toString() ?? '';
          _phoneController.text = user['phone_number']?.toString() ?? '';
          _bioController.text = user['bio']?.toString() ?? '';
          
          // Safely handle gender
          final genderValue = user['gender']?.toString().toLowerCase();
          print('DEBUG: Gender from API: $genderValue');
          
          if (genderValue != null && validGenders.contains(genderValue)) {
            _selectedGender = genderValue;
          } else {
            _selectedGender = null;
            print('DEBUG: Invalid or null gender, setting to null');
          }
          
          // Safely handle age
          final ageValue = user['age'];
          print('DEBUG: Age from API: $ageValue (${ageValue.runtimeType})');
          
          if (ageValue != null) {
            int? ageInt;
            
            if (ageValue is int) {
              ageInt = ageValue;
            } else if (ageValue is String) {
              ageInt = int.tryParse(ageValue);
            } else if (ageValue is double) {
              ageInt = ageValue.round();
            }
            
            if (ageInt != null && ageInt >= minAge && ageInt <= maxAge) {
              _selectedAge = ageInt.toString();
              print('DEBUG: Setting age to: $_selectedAge');
            } else {
              _selectedAge = null;
              print('DEBUG: Invalid age range, setting to null');
            }
          } else {
            _selectedAge = null;
          }
          
          _isInitialized = true;
        });
      } else {
        print('DEBUG: User data is null');
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e, stackTrace) {
      print('Error loading user data: $e');
      print('StackTrace: $stackTrace');
      setState(() {
        _isInitialized = true;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading user data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pickImage(bool isProfile) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (pickedFile != null && mounted) {
        setState(() {
          if (isProfile) {
            _profileImage = File(pickedFile.path);
          } else {
            _coverImage = File(pickedFile.path);
          }
        });
      }
    } catch (e) {
      print('Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick image: $e')),
        );
      }
    }
  }

  Future<void> _updateProfile() async {
  // Add null safety for form key
  if (_formKey.currentState == null) {
    print("DEBUG: Form key is null");
    return;
  }
  
  if (!_formKey.currentState!.validate()) {
    print("DEBUG: Form validation failed");
    return;
  }

  setState(() {
    _isLoading = true;
  });

  try {
    print("DEBUG: Starting profile update...");
    print("DEBUG: Name=${_nameController.text}, Gender=$_selectedGender, Age=$_selectedAge");

    // Validate required fields
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Name is required')),
      );
      setState(() { _isLoading = false; });
      return;
    }

    final result = await _userService.updateProfile(
      name: _nameController.text.trim(),
      surname: _surnameController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      bio: _bioController.text.trim(),
      gender: _selectedGender,
      age: _selectedAge != null && _selectedAge!.isNotEmpty ? int.tryParse(_selectedAge!) : null,
      profileImage: _profileImage,
      coverImage: _coverImage,
    );

    print("DEBUG: Server response received: $result");

    if (mounted) {
      // Better null safety check
      if (result.containsKey('success') && result['success'] == true) {
        print("DEBUG: Profile update successful, refreshing user data...");
        
        final auth = Provider.of<AuthProvider>(context, listen: false);
        await auth.loadUserData();
        
        setState(() {
          _profileImage = null;
          _coverImage = null;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message']?.toString() ?? 'Profile updated successfully'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      } else {
        print("DEBUG: Profile update failed: ${result['message']}");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message']?.toString() ?? 'Failed to update profile'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  } catch (e, stackTrace) {
    print("DEBUG: Exception in _updateProfile: $e");
    print("StackTrace: $stackTrace");
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating profile: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }
}

  Future<void> _updatePassword() async {
    if (_newPasswordController.text.trim().isEmpty || 
        _currentPasswordController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all password fields')),
      );
      return;
    }

    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New passwords do not match')),
      );
      return;
    }

    if (_newPasswordController.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password must be at least 6 characters')),
      );
      return;
    }

    setState(() {
      _isPasswordLoading = true;
    });

    try {
      final result = await _userService.updatePassword(
        currentPassword: _currentPasswordController.text.trim(),
        newPassword: _newPasswordController.text.trim(),
      );

      if (mounted) {
        if (result['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Password updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
          _currentPasswordController.clear();
          _newPasswordController.clear();
          _confirmPasswordController.clear();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Failed to update password'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('Password update error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating password: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPasswordLoading = false;
        });
      }
    }
  }

  @override
Widget build(BuildContext context) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  
  // Show loading while initializing
  if (!_isInitialized) {
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Center(
        child: CircularProgressIndicator(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  return Scaffold(
    backgroundColor: Colors.transparent,
    body: Form( // ADD FORM WIDGET HERE - This is crucial
      key: _formKey,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0A0A0A),
                    Color(0xFF1A1A2E),
                    Color(0xFF16213E),
                  ],
                )
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF8FAFC),
                    Color(0xFFE2E8F0),
                    Color(0xFFCBD5E1),
                  ],
                ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Theme Toggle Button
              Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Consumer<ThemeProvider>(
                    builder: (context, themeProvider, child) {
                      return Container(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(
                            color: theme.colorScheme.onSurface.withOpacity(0.1),
                            width: 1,
                          ),
                        ),
                        child: IconButton(
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: Icon(
                              themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode,
                              key: ValueKey(themeProvider.isDarkMode),
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          onPressed: themeProvider.toggleTheme,
                          tooltip: themeProvider.isDarkMode ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                        ),
                      );
                    },
                  ),
                ),
              ),
              
              // Main Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Header Text
                          Text(
                            'Profile Settings',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Update your personal information',
                            style: TextStyle(
                              fontSize: 16,
                              color: theme.colorScheme.onSurface.withOpacity(0.6),
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 32),

                          // Profile Images Section - Stacked vertically
                          Column(
                            children: [
                              _buildImageCard(
                                context: context,
                                title: 'Profile Picture',
                                imageUrl: Provider.of<AuthProvider>(context).user?['profile_image_url'],
                                isProfile: true,
                              ),
                              const SizedBox(height: 16),
                              _buildImageCard(
                                context: context,
                                title: 'Cover Photo',
                                imageUrl: Provider.of<AuthProvider>(context).user?['cover_image_url'],
                                isProfile: false,
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          
                          // Personal Information Section
                          _buildSectionCard(
                            theme: theme,
                            icon: Icons.person_outline_rounded,
                            title: 'Personal Information',
                            children: [
                              // Name and Surname Row
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildTextField(
                                      controller: _nameController,
                                      label: 'Name',
                                      icon: Icons.person_rounded,
                                      validator: (value) {
                                        if (value == null || value.trim().isEmpty) {
                                          return 'Please enter your name';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildTextField(
                                      controller: _surnameController,
                                      label: 'Surname',
                                      icon: Icons.person_outline_rounded,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              
                              // Phone Field
                              _buildTextField(
                                controller: _phoneController,
                                label: 'Phone Number',
                                icon: Icons.phone_rounded,
                                keyboardType: TextInputType.phone,
                              ),
                              const SizedBox(height: 16),
                              
                              // Bio Field
                              _buildTextField(
                                controller: _bioController,
                                label: 'Bio',
                                icon: Icons.info_outline_rounded,
                                maxLines: 3,
                              ),
                              const SizedBox(height: 16),
                              
                              // Gender and Age Row
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildGenderDropdown(theme),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildAgeDropdown(theme),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              
                              // Update Profile Button
                              SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _updateProfile,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.colorScheme.primary,
                                    foregroundColor: isDark ? Colors.black : Colors.white,
                                    elevation: 0,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: isDark ? Colors.black : Colors.white,
                                          ),
                                        )
                                      : const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.check_circle_outline_rounded, size: 20),
                                            SizedBox(width: 8),
                                            Text(
                                              'Update Profile',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 24),
                          
                          // Change Password Section
                          _buildSectionCard(
                            theme: theme,
                            icon: Icons.lock_outline_rounded,
                            title: 'Change Password',
                            children: [
                              _buildTextField(
                                controller: _currentPasswordController,
                                label: 'Current Password',
                                icon: Icons.lock_outline_rounded,
                                obscureText: true,
                              ),
                              const SizedBox(height: 16),
                              
                              _buildTextField(
                                controller: _newPasswordController,
                                label: 'New Password',
                                icon: Icons.lock_rounded,
                                obscureText: true,
                                validator: (value) {
                                  if (value != null && value.isNotEmpty && value.length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              
                              _buildTextField(
                                controller: _confirmPasswordController,
                                label: 'Confirm New Password',
                                icon: Icons.lock_clock_rounded,
                                obscureText: true,
                              ),
                              const SizedBox(height: 24),
                              
                              // Update Password Button
                              SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: ElevatedButton(
                                  onPressed: _isPasswordLoading ? null : _updatePassword,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: theme.colorScheme.secondary,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: _isPasswordLoading
                                      ? SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.security_rounded, size: 20),
                                            SizedBox(width: 8),
                                            Text(
                                              'Update Password',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildSectionCard({
    required ThemeData theme,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.onSurface.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: theme.colorScheme.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }

  Widget _buildImageCard({
    required BuildContext context,
    required String title,
    required String? imageUrl,
    required bool isProfile,
  }) {
    final theme = Theme.of(context);
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.onSurface.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // Image Preview - Larger size
              Container(
                width: isProfile ? 100 : 120,
                height: isProfile ? 100 : 80,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(isProfile ? 50 : 12),
                  border: Border.all(
                    color: theme.colorScheme.outline.withOpacity(0.3),
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(isProfile ? 50 : 12),
                  child: _getImageWidget(isProfile, imageUrl, theme),
                ),
              ),
              const SizedBox(width: 16),
              // Upload Button - Full width
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _pickImage(isProfile),
                      icon: Icon(
                        Icons.upload_rounded,
                        color: theme.colorScheme.primary,
                        size: 18,
                      ),
                      label: Text(
                        'Upload ${isProfile ? "Profile" : "Cover"}',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                        foregroundColor: theme.colorScheme.primary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isProfile 
                          ? 'Recommended: 500x500 px'
                          : 'Recommended: 1200x400 px',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withOpacity(0.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final theme = Theme.of(context);
    
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      style: TextStyle(
        color: theme.colorScheme.onSurface,
        fontSize: 16,
      ),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(
          icon,
          color: theme.colorScheme.onSurface.withOpacity(0.6),
          size: 20,
        ),
        filled: true,
        fillColor: theme.colorScheme.surface.withOpacity(0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: theme.colorScheme.onSurface.withOpacity(0.1),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: theme.colorScheme.primary,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 1,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 2,
          ),
        ),
        labelStyle: TextStyle(
          color: theme.colorScheme.onSurface.withOpacity(0.6),
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      ),
    );
  }

  Widget _buildGenderDropdown(ThemeData theme) {
    return DropdownButtonFormField<String>(
      value: _selectedGender,
      decoration: InputDecoration(
        labelText: 'Gender',
        prefixIcon: Icon(
          Icons.wc_rounded,
          color: theme.colorScheme.onSurface.withOpacity(0.6),
          size: 20,
        ),
        filled: true,
        fillColor: theme.colorScheme.surface.withOpacity(0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: theme.colorScheme.onSurface.withOpacity(0.1),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: theme.colorScheme.primary,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 1,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 2,
          ),
        ),
        labelStyle: TextStyle(
          color: theme.colorScheme.onSurface.withOpacity(0.6),
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      ),
      items: validGenders.map((String value) {
        return DropdownMenuItem<String>(
          value: value,
          child: Text(
            value.substring(0, 1).toUpperCase() + value.substring(1),
            style: TextStyle(
              color: theme.colorScheme.onSurface,
            ),
          ),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _selectedGender = value;
        });
      },
      dropdownColor: theme.colorScheme.surface,
      style: TextStyle(
        color: theme.colorScheme.onSurface,
        fontSize: 16,
      ),
    );
  }

  Widget _buildAgeDropdown(ThemeData theme) {
    return DropdownButtonFormField<String>(
      value: _selectedAge,
      decoration: InputDecoration(
        labelText: 'Age',
        prefixIcon: Icon(
          Icons.cake_rounded,
          color: theme.colorScheme.onSurface.withOpacity(0.6),
          size: 20,
        ),
        filled: true,
        fillColor: theme.colorScheme.surface.withOpacity(0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: theme.colorScheme.onSurface.withOpacity(0.1),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: theme.colorScheme.primary,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 1,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Colors.red,
            width: 2,
          ),
        ),
        labelStyle: TextStyle(
          color: theme.colorScheme.onSurface.withOpacity(0.6),
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      ),
      items: List.generate(maxAge - minAge + 1, (index) {
        final age = (index + minAge).toString();
        return DropdownMenuItem<String>(
          value: age,
          child: Text(
            age,
            style: TextStyle(
              color: theme.colorScheme.onSurface,
            ),
          ),
        );
      }),
      onChanged: (value) {
        setState(() {
          _selectedAge = value;
        });
      },
      dropdownColor: theme.colorScheme.surface,
      style: TextStyle(
        color: theme.colorScheme.onSurface,
        fontSize: 16,
      ),
    );
  }

  Widget _getImageWidget(bool isProfile, String? imageUrl, ThemeData theme) {
    // Show newly selected image first
    if (isProfile && _profileImage != null) {
      return Image.file(_profileImage!, fit: BoxFit.cover);
    } else if (!isProfile && _coverImage != null) {
      return Image.file(_coverImage!, fit: BoxFit.cover);
    } 
    // Show existing image from server
    else if (imageUrl != null && imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl, 
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                  : null,
              color: theme.colorScheme.primary,
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          print('Image load error: $error');
          return Container(
            color: theme.colorScheme.surface.withOpacity(0.5),
            child: Icon(
              isProfile ? Icons.person_rounded : Icons.photo_library_rounded,
              size: isProfile ? 40 : 30,
              color: theme.colorScheme.onSurface.withOpacity(0.4),
            ),
          );
        },
      );
    } 
    // Show placeholder
    else {
      return Container(
        color: theme.colorScheme.surface.withOpacity(0.5),
        child: Icon(
          isProfile ? Icons.person_rounded : Icons.photo_library_rounded,
          size: isProfile ? 40 : 30,
          color: theme.colorScheme.onSurface.withOpacity(0.4),
        ),
      );
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _nameController.dispose();
    _surnameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }


  // Test button widget
Widget _buildCrashlyticsTestButton() {
  return ElevatedButton.icon(
    onPressed: () {
      // Test crash (only for testing!)
      FirebaseCrashlytics.instance.crash();
    },
    icon: const Icon(Icons.bug_report),
    label: const Text('Test Crashlytics'),
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.red,
      foregroundColor: Colors.white,
    ),
  );
}

// Test non-fatal error
void testNonFatalError() {
  try {
    throw Exception('This is a test non-fatal error');
  } catch (e, stack) {
    FirebaseCrashlytics.instance.recordError(e, stack, reason: 'Test error from button');
  }
}

// Log custom message
void logCustomMessage(String message) {
  FirebaseCrashlytics.instance.log(message);
}

// Set custom keys
void setCustomDebugInfo() {
  FirebaseCrashlytics.instance.setCustomKey('screen', 'Settings');
  FirebaseCrashlytics.instance.setCustomKey('action', 'test_button_pressed');
}
}