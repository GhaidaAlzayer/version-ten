final List<Map<String, dynamic>> mockHospitals = [
  {
    'id': '1',
    'name': 'King Fahd University Hospital',
    'nameAr': 'مستشفى الملك فهد الجامعي',
    'address': 'Al Khobar, Eastern Province',
    'distance': '2.3 km',
    'phone': '+966 13 896 0000',
    'queueCounts': {'stable': 12, 'moderate': 5, 'critical': 2},
    'departments': ['Emergency', 'Surgery', 'ICU', 'Pediatrics'],
  },
  {
    'id': '2',
    'name': 'Al-Mana General Hospital',
    'nameAr': 'مستشفى المانع العام',
    'address': 'Jubail, Eastern Province',
    'distance': '5.8 km',
    'phone': '+966 13 361 2222',
    'queueCounts': {'stable': 8, 'moderate': 3, 'critical': 1},
    'departments': ['Emergency', 'Outpatient', 'Pediatrics'],
  },
  {
    'id': '3',
    'name': 'Dr. Sulaiman Al Habib Hospital',
    'nameAr': 'مستشفى د. سليمان الحبيب',
    'address': 'Khobar, Eastern Province',
    'distance': '3.1 km',
    'phone': '+966 13 888 0000',
    'queueCounts': {'stable': 15, 'moderate': 7, 'critical': 3},
    'departments': ['Emergency', 'Cardiology', 'Neurology'],
  },
  {
    'id': '4',
    'name': 'Saudi German Hospital',
    'nameAr': 'المستشفى السعودي الألماني',
    'address': 'Dammam, Eastern Province',
    'distance': '7.5 km',
    'phone': '+966 13 826 8888',
    'queueCounts': {'stable': 10, 'moderate': 4, 'critical': 2},
    'departments': ['Emergency', 'Orthopedics', 'Maternity'],
  },
];

final Map<String, dynamic> mockActiveTicket = {
  'ticketNumber': 'QL-2024-001234',
  'hospitalName': 'King Fahd University Hospital',
  'department': 'Emergency Department',
  'status': 'waiting',
  'triageLevel': 'moderate',
  'queuePosition': 7,
  'totalInQueue': 24,
  'estimatedWait': '45 minutes',
  'createdAt': DateTime.now().subtract(const Duration(minutes: 15)),
};

final List<Map<String, dynamic>> mockPastTickets = [
  {
    'ticketNumber': 'QL-2024-001200',
    'hospitalName': 'King Fahd University Hospital',
    'department': 'Emergency Department',
    'status': 'completed',
    'date': DateTime.now().subtract(const Duration(days: 3)),
    'duration': '2h 15m',
  },
  {
    'ticketNumber': 'QL-2024-001150',
    'hospitalName': 'Al-Mana General Hospital',
    'department': 'Outpatient',
    'status': 'cancelled',
    'date': DateTime.now().subtract(const Duration(days: 7)),
    'duration': '—',
  },
];

final List<Map<String, dynamic>> mockVisitHistory = [
  {
    'date': DateTime.now().subtract(const Duration(days: 3)),
    'hospitalName': 'King Fahd University Hospital',
    'department': 'Emergency Department',
    'ticketNumber': 'QL-2024-001200',
    'triageLevel': 'moderate',
    'duration': '2h 15m',
    'status': 'completed',
    'doctorName': 'Dr. Ahmed Al-Rashid',
    'diagnosis': 'Minor injury - treated and released',
    'prescriptions': 'Pain reliever, topical ointment',
    'followUpDate': DateTime.now().add(const Duration(days: 7)),
  },
  {
    'date': DateTime.now().subtract(const Duration(days: 14)),
    'hospitalName': 'Dr. Sulaiman Al Habib Hospital',
    'department': 'Cardiology',
    'ticketNumber': 'QL-2024-001100',
    'triageLevel': 'stable',
    'duration': '1h 30m',
    'status': 'completed',
    'doctorName': 'Dr. Fatima Hassan',
    'diagnosis': 'Routine check-up - all clear',
    'prescriptions': 'None',
    'followUpDate': null,
  },
];

final List<String> botGreetings = [
  "Hello! I'm your QLife AI assistant. How can I help you today?",
  "Hi there! I'm here to help with your medical questions.",
];

final Map<String, String> botResponses = {
  'symptom':
      "I'll help you assess your symptoms. Please describe what you're experiencing.",
  'hospital':
      "I can help you find the nearest hospital. What type of care do you need?",
  'emergency':
      "⚠️ If this is a life-threatening emergency, please call 997 immediately or request an ambulance through the app.",
};

// ── Notifications ─────────────────────────────────────────────────────────────
final List<Map<String, dynamic>> mockNotifications = [
  {
    'id': '1',
    'type': 'system',
    'title': 'Welcome to QLife! 👋',
    'message': 'We\'re glad you\'re here. Explore nearby hospitals or book your first queue.',
    'time': DateTime.now(),
    'read': false,
  },
];

final Map<String, dynamic> mockUserProfile = {
  'name': 'Ahmed Al-Rashid',
  'email': 'ahmed.rashid@example.com',
  'nationalId': '1234567890',
  'dateOfBirth': DateTime(1990, 5, 15),
  'gender': 'Male',
  'phone': '+966 50 123 4567',
  'bloodType': 'O+',
  'height': 175,
  'weight': 78,
  'allergies': ['Penicillin', 'Peanuts'],
  'chronicDiseases': ['Hypertension'],
  'medications': [
    {'name': 'Lisinopril', 'dosage': '10mg', 'frequency': 'Once daily'},
  ],
  'vaccinations': [
    {'name': 'COVID-19', 'date': DateTime(2023, 3, 15)},
  ],
  'emergencyContact': {
    'name': 'Sara Al-Rashid',
    'relationship': 'Spouse',
    'phone': '+966 50 987 6543',
  },
};

final List<Map<String, dynamic>> mockDepartments = [
  {'name': 'Emergency Department', 'waitTime': '45 min', 'queuePosition': 12},
  {'name': 'Outpatient Clinic', 'waitTime': '20 min', 'queuePosition': 5},
  {'name': 'Surgery', 'waitTime': '1h 30min', 'queuePosition': 3},
  {'name': 'Pediatrics', 'waitTime': '35 min', 'queuePosition': 8},
];