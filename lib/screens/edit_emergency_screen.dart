import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../providers/emergency_provider.dart';
import '../providers/medication_provider.dart';
import '../models/emergency_info.dart';
import '../theme/app_theme.dart';

class EditEmergencyScreen extends StatefulWidget {
  const EditEmergencyScreen({super.key});

  @override
  State<EditEmergencyScreen> createState() => _EditEmergencyScreenState();
}

class _EditEmergencyScreenState extends State<EditEmergencyScreen> {
  final _formKey = GlobalKey<FormState>();

  // Dropdown field values
  String? _selectedBloodGroup;
  final List<String> _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'O+',
    'O-',
    'AB+',
    'AB-',
  ];

  // Text controllers
  final TextEditingController _allergiesController = TextEditingController();
  final TextEditingController _medicationsController = TextEditingController();
  final TextEditingController _medicalConditionsController =
      TextEditingController();
  final TextEditingController _specialNotesController = TextEditingController();

  // Contact controllers
  final TextEditingController _contact1NameController = TextEditingController();
  final TextEditingController _contact1PhoneController =
      TextEditingController();
  final TextEditingController _contact2NameController = TextEditingController();
  final TextEditingController _contact2PhoneController =
      TextEditingController();
  final TextEditingController _contact3NameController = TextEditingController();
  final TextEditingController _contact3PhoneController =
      TextEditingController();

  // Switch field
  bool _isOrganDonor = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadExistingData();
    });
  }

  void _loadExistingData() {
    final emergencyProvider = Provider.of<EmergencyProvider>(
      context,
      listen: false,
    );
    final info = emergencyProvider.emergencyInfo;

    if (info != null) {
      setState(() {
        _selectedBloodGroup = info.bloodGroup;
        _allergiesController.text = info.allergies ?? '';
        _medicationsController.text = info.medications ?? '';
        _medicalConditionsController.text = info.medicalConditions ?? '';
        _isOrganDonor = info.organDonor ?? false;
        _specialNotesController.text = info.specialNotes ?? '';
        _contact1NameController.text = info.contact1Name ?? '';
        _contact1PhoneController.text = info.contact1Phone ?? '';
        _contact2NameController.text = info.contact2Name ?? '';
        _contact2PhoneController.text = info.contact2Phone ?? '';
        _contact3NameController.text = info.contact3Name ?? '';
        _contact3PhoneController.text = info.contact3Phone ?? '';
      });
    }
  }

  void _saveEmergencyInfo() async {
    if (_formKey.currentState!.validate()) {
      final emergencyProvider = Provider.of<EmergencyProvider>(
        context,
        listen: false,
      );

      final emergencyInfo = EmergencyInfo(
        bloodGroup: _selectedBloodGroup,
        allergies: _allergiesController.text.trim().isNotEmpty
            ? _allergiesController.text.trim()
            : null,
        medications: _medicationsController.text.trim().isNotEmpty
            ? _medicationsController.text.trim()
            : null,
        medicalConditions: _medicalConditionsController.text.trim().isNotEmpty
            ? _medicalConditionsController.text.trim()
            : null,
        organDonor: _isOrganDonor,
        specialNotes: _specialNotesController.text.trim().isNotEmpty
            ? _specialNotesController.text.trim()
            : null,
        contact1Name: _contact1NameController.text.trim().isNotEmpty
            ? _contact1NameController.text.trim()
            : null,
        contact1Phone: _contact1PhoneController.text.trim().isNotEmpty
            ? _contact1PhoneController.text.trim()
            : null,
        contact2Name: _contact2NameController.text.trim().isNotEmpty
            ? _contact2NameController.text.trim()
            : null,
        contact2Phone: _contact2PhoneController.text.trim().isNotEmpty
            ? _contact2PhoneController.text.trim()
            : null,
        contact3Name: _contact3NameController.text.trim().isNotEmpty
            ? _contact3NameController.text.trim()
            : null,
        contact3Phone: _contact3PhoneController.text.trim().isNotEmpty
            ? _contact3PhoneController.text.trim()
            : null,
      );

      try {
        await emergencyProvider.saveEmergencyInfo(emergencyInfo);
        try {
          if (mounted) {
            Provider.of<MedicationProvider>(context, listen: false).loadTodayMedications();
          }
        } catch (_) {}
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Emergency information saved successfully!'),
              backgroundColor: AppTheme.softMint,
            ),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error saving: $e'),
              backgroundColor: AppTheme.gentleCoral,
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _allergiesController.dispose();
    _medicationsController.dispose();
    _medicalConditionsController.dispose();
    _specialNotesController.dispose();
    _contact1NameController.dispose();
    _contact1PhoneController.dispose();
    _contact2NameController.dispose();
    _contact2PhoneController.dispose();
    _contact3NameController.dispose();
    _contact3PhoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamWhite,
      appBar: AppBar(
        title: Text(
          '✏️ ${tr('update_info')}',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppTheme.calmBlue,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Blood Group Dropdown
              Text(
                '🩸 ${tr('blood_group')}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedBloodGroup,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                items: _bloodGroups.map((String bloodGroup) {
                  return DropdownMenuItem<String>(
                    value: bloodGroup,
                    child: Text(
                      bloodGroup,
                      style: const TextStyle(fontSize: 16),
                    ),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    _selectedBloodGroup = newValue;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select blood group';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Allergies
              Text(
                '⚠️ ${tr('allergies')}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _allergiesController,
                decoration: InputDecoration(
                  hintText: 'e.g., Peanuts, Penicillin',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),

              // Medications
              Text(
                '💊 ${tr('medications')}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _medicationsController,
                decoration: InputDecoration(
                  hintText: 'e.g., Metformin 500mg, Aspirin 75mg',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),

              // Medical Conditions
              Text(
                '🏥 ${tr('medical_conditions')}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _medicalConditionsController,
                decoration: InputDecoration(
                  hintText: 'e.g., Diabetes Type 2, Hypertension',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),

              // Organ Donor Switch
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.lightGray),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '❤️ ${tr('organ_donor')}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    Switch(
                      value: _isOrganDonor,
                      onChanged: (bool value) {
                        setState(() {
                          _isOrganDonor = value;
                        });
                      },
                      activeThumbColor: AppTheme.softMint,
                      activeTrackColor: AppTheme.softMint.withValues(alpha: 0.5),
                      inactiveThumbColor: AppTheme.lightGray,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Special Notes
              Text(
                '📝 ${tr('special_notes')}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _specialNotesController,
                decoration: InputDecoration(
                  hintText: 'e.g., Hearing aid - right ear',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 30),

              // Contacts Section
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.lightGray.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📞 ${tr('emergency_contacts')}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Contact 1
                    const Text(
                      'Contact 1',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.calmBlue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _contact1NameController,
                            decoration: InputDecoration(
                              hintText: 'Name',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _contact1PhoneController,
                            decoration: InputDecoration(
                              hintText: 'Phone',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            keyboardType: TextInputType.phone,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Contact 2
                    const Text(
                      'Contact 2',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.calmBlue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _contact2NameController,
                            decoration: InputDecoration(
                              hintText: 'Name',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _contact2PhoneController,
                            decoration: InputDecoration(
                              hintText: 'Phone',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            keyboardType: TextInputType.phone,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Contact 3
                    const Text(
                      'Contact 3',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.calmBlue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _contact3NameController,
                            decoration: InputDecoration(
                              hintText: 'Name',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _contact3PhoneController,
                            decoration: InputDecoration(
                              hintText: 'Phone',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            keyboardType: TextInputType.phone,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Save Button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _saveEmergencyInfo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.calmBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 4,
                  ),
                  child: Text(
                    '💾 ${tr('save_info')}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
