class EmergencyInfo {
  int? id;
  String? bloodGroup;
  String? allergies;
  String? medications;
  String? medicalConditions;
  bool? organDonor;
  String? specialNotes;
  String? contact1Name;
  String? contact1Phone;
  String? contact2Name;
  String? contact2Phone;
  String? contact3Name;
  String? contact3Phone;
  String? updatedAt;

  EmergencyInfo({
    this.id,
    this.bloodGroup,
    this.allergies,
    this.medications,
    this.medicalConditions,
    this.organDonor,
    this.specialNotes,
    this.contact1Name,
    this.contact1Phone,
    this.contact2Name,
    this.contact2Phone,
    this.contact3Name,
    this.contact3Phone,
    this.updatedAt,
  });

  bool get isEmpty {
    return (bloodGroup == null || bloodGroup!.isEmpty) &&
        (allergies == null || allergies!.isEmpty) &&
        (medications == null || medications!.isEmpty) &&
        (medicalConditions == null || medicalConditions!.isEmpty) &&
        (specialNotes == null || specialNotes!.isEmpty) &&
        (contact1Name == null || contact1Name!.isEmpty) &&
        (contact2Name == null || contact2Name!.isEmpty) &&
        (contact3Name == null || contact3Name!.isEmpty);
  }

  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toMap() {
    return {
      'blood_group': bloodGroup,
      'allergies': allergies,
      'medications': medications,
      'medical_conditions': medicalConditions,
      'organ_donor': organDonor == true ? 1 : 0,
      'special_notes': specialNotes,
      'contact1_name': contact1Name,
      'contact1_phone': contact1Phone,
      'contact2_name': contact2Name,
      'contact2_phone': contact2Phone,
      'contact3_name': contact3Name,
      'contact3_phone': contact3Phone,
      'updated_at': updatedAt,
    };
  }

  factory EmergencyInfo.fromMap(Map<String, dynamic> map) {
    return EmergencyInfo(
      id: map['id'],
      bloodGroup: map['blood_group'],
      allergies: map['allergies'],
      medications: map['medications'],
      medicalConditions: map['medical_conditions'],
      organDonor: map['organ_donor'] == 1 || map['organ_donor'] == true,
      specialNotes: map['special_notes'],
      contact1Name: map['contact1_name'],
      contact1Phone: map['contact1_phone'],
      contact2Name: map['contact2_name'],
      contact2Phone: map['contact2_phone'],
      contact3Name: map['contact3_name'],
      contact3Phone: map['contact3_phone'],
      updatedAt: map['updated_at'],
    );
  }
}
