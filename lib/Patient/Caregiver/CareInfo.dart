// lib/screens/CaregiverInfoScreen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;
import '../../shared/message.dart';
import '../../models/caregiver_profile.dart';
import '../../models/rating.dart';

class CaregiverInfoScreen extends StatefulWidget {
  final String? caregiverId;

  const CaregiverInfoScreen({super.key, this.caregiverId});

  @override
  State<CaregiverInfoScreen> createState() => _CaregiverInfoScreenState();
}

class _CaregiverInfoScreenState extends State<CaregiverInfoScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final String _currentUserId;
  String _currentUserName = 'Patient';
  String _currentUserPhoto = '';

  CaregiverProfile? _caregiver;
  bool _isLoading = true;
  bool _isExpanded = false;
  String? _caregiverId;

  static const Color pink = Color(0xFFE91E63);
  static const Color green = Color(0xFF00B894);
  static const Color blue = Color(0xFF2196F3);

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushReplacementNamed('/login');
      });
      return;
    }
    _currentUserId = user.uid;
    _loadPatientInfo();
    _loadCaregiverAssignment();
  }

  Future<void> _loadPatientInfo() async {
    try {
      final doc = await _firestore.collection('patient_profiles').doc(_currentUserId).get();
      if (doc.exists && doc.data() != null) {
        setState(() {
          _currentUserName = doc.data()!['fullName'] ?? 'Patient';
          _currentUserPhoto = doc.data()!['profilePhotoUrl'] ?? '';
        });
      }
    } catch (e) {
      debugPrint('Error loading patient info: $e');
    }
  }

  Future<void> _loadCaregiverAssignment() async {
    try {
      if (widget.caregiverId != null) {
        _caregiverId = widget.caregiverId;
        await _loadCaregiverInfo();
        return;
      }

      final assignmentQuery = await _firestore
          .collection('caregiver_assignments')
          .where('patientId', isEqualTo: _currentUserId)
          .where('status', isEqualTo: 'active')
          .where('removedAt', isEqualTo: null)
          .limit(1)
          .get();

      if (assignmentQuery.docs.isNotEmpty) {
        final assignment = assignmentQuery.docs.first.data();
        _caregiverId = assignment['caregiverId'];
        await _loadCaregiverInfo();
      } else {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No active caregiver assigned'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error loading caregiver assignment: $e');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading caregiver assignment: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadCaregiverInfo() async {
    if (_caregiverId == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final querySnapshot = await _firestore
          .collection('caregiver_profile')
          .where('caregiverId', isEqualTo: _caregiverId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        final data = doc.data();
        
        setState(() {
          _caregiver = CaregiverProfile(
            id: doc.id,
            caregiverId: data['caregiverId'] ?? '',
            firstName: data['firstName'] ?? '',
            lastName: data['lastName'] ?? '',
            email: data['email'] ?? '',
            phone: data['phone'] ?? '',
            bio: data['bio'] ?? '',
            experienceYears: (data['experienceYears'] as num?)?.toInt() ?? 0,
            hourlyRate: (data['hourlyRate'] as num?)?.toDouble() ?? 0.0,
            availableHoursPerWeek: (data['availableHoursPerWeek'] as num?)?.toInt() ?? 0,
            licenseNumber: data['licenseNumber'] ?? '',
            education: data['education'] ?? '',
            employmentHistory: data['employmentHistory'] ?? '',
            otherExperience: data['otherExperience'] ?? '',
            skills: List<String>.from(data['skills'] ?? []),
            languages: List<String>.from(data['languages'] ?? []),
            certifications: List<Map<String, dynamic>>.from(data['certifications'] ?? []).map((cert) => Certification(
              name: cert['name'] ?? '',
              imageUrl: cert['imageUrl'] ?? '',
            )).toList(),
            profilePhotoUrl: data['profilePhotoUrl'] ?? '',
            verificationIdUrl: data['verificationIdUrl'] ?? '',
            createdAt: data['createdAt']?.toDate(),
          );
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Caregiver profile not found'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error loading caregiver info: $e');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading caregiver: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _makePhoneCall() async {
    if (_caregiver?.phone == null || _caregiver!.phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Phone number not available'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final url = Uri.parse('tel:${_caregiver!.phone}');
    if (await url_launcher.canLaunchUrl(url)) {
      await url_launcher.launchUrl(url);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not make phone call'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _sendMessage() {
    if (_caregiver == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MessageScreen(
          patientName: _currentUserName,
          patientPhoto: _currentUserPhoto,
          patientId: _currentUserId,
          caregiverId: _caregiver!.caregiverId,
          caregiverName: '${_caregiver!.firstName} ${_caregiver!.lastName}',
          caregiverPhoto: _caregiver!.profilePhotoUrl ?? '',
        ),
      ),
    );
  }

  void _showCertificationImage(String imageUrl, String name) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: Colors.white,
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.network(
                      imageUrl,
                      width: MediaQuery.of(context).size.width * 0.8,
                      height: MediaQuery.of(context).size.height * 0.6,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Container(
                        width: MediaQuery.of(context).size.width * 0.8,
                        height: MediaQuery.of(context).size.height * 0.6,
                        color: Colors.grey[200],
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline, size: 48, color: Colors.grey[400]),
                            const SizedBox(height: 8),
                            Text('Failed to load image', style: TextStyle(color: Colors.grey[600])),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // UPDATED PAYMENT MODAL FUNCTION - FIXED OVERFLOW
  void _showPaymentModal() {
    if (_caregiver == null) return;

    double hours = 1.0;
    const double deductionPercentage = 10.0;
    final hoursController = TextEditingController(text: '1');
    
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            double hourlyRate = _caregiver!.hourlyRate;
            double totalAmount = hours * hourlyRate;
            double deductionAmount = (totalAmount * deductionPercentage) / 100;
            double netAmount = totalAmount - deductionAmount;
            
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.9,
                  maxHeight: MediaQuery.of(context).size.height * 0.85,
                ),
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Payment Details', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.black87)),
                        IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close, color: Colors.grey[600])),
                      ],
                    ),
                    const SizedBox(height: 20),
                    
                    // Caregiver Info
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: pink.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: pink.withOpacity(0.2),
                            backgroundImage: _caregiver!.profilePhotoUrl != null && _caregiver!.profilePhotoUrl!.isNotEmpty
                                ? NetworkImage(_caregiver!.profilePhotoUrl!)
                                : null,
                            child: _caregiver!.profilePhotoUrl != null && _caregiver!.profilePhotoUrl!.isNotEmpty
                                ? null
                                : Text('${_caregiver!.firstName[0]}${_caregiver!.lastName[0]}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: pink)),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${_caregiver!.firstName} ${_caregiver!.lastName}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
                                Text('Caregiver', style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Hours Selection
                            Text('Hours of Service', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87)),
                            const SizedBox(height: 12),
                            
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: hoursController,
                                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                                      decoration: InputDecoration(
                                        hintText: 'Enter hours',
                                        border: InputBorder.none,
                                        suffixText: 'hours',
                                        suffixStyle: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500),
                                      ),
                                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: pink),
                                      onChanged: (value) {
                                        if (value.isNotEmpty) {
                                          final parsedValue = double.tryParse(value);
                                          if (parsedValue != null && parsedValue >= 0.5) {
                                            setState(() => hours = parsedValue);
                                          }
                                        }
                                      },
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        onPressed: hours > 0.5 ? () {
                                          setState(() {
                                            hours -= 0.5;
                                            hoursController.text = hours.toStringAsFixed(1);
                                          });
                                        } : null,
                                        icon: Icon(Icons.remove_circle_outline, color: hours > 0.5 ? pink : Colors.grey[300]),
                                        iconSize: 36,
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          setState(() {
                                            hours += 0.5;
                                            hoursController.text = hours.toStringAsFixed(1);
                                          });
                                        },
                                        icon: Icon(Icons.add_circle_outline, color: pink),
                                        iconSize: 36,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('Minimum: 0.5 hours • Use decimal values (e.g., 1.5, 2.25)', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                            
                            const SizedBox(height: 24),
                            
                            // Payment Breakdown
                            Text('Payment Breakdown', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87)),
                            const SizedBox(height: 16),
                            
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey)),
                              child: Column(
                                children: [
                                  // Hourly Rate - FIXED OVERFLOW
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Text('Hourly Rate', 
                                          style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text('\$${hourlyRate.toStringAsFixed(2)}/hour',
                                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
                                          textAlign: TextAlign.right,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  
                                  // Hours - FIXED OVERFLOW
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Text('Hours',
                                          style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text('$hours hour${hours == 1 ? '' : 's'}',
                                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87),
                                          textAlign: TextAlign.right,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  
                                  // Total Amount - FIXED OVERFLOW
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Text('Total Amount',
                                          style: TextStyle(fontSize: 15, color: Colors.black87),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text('\$${totalAmount.toStringAsFixed(2)}',
                                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: green),
                                          textAlign: TextAlign.right,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Platform Fee - FIXED OVERFLOW
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.orange)),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          flex: 2,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('Platform Fee', 
                                                style: TextStyle(fontSize: 14, color: Colors.orange[800], fontWeight: FontWeight.w600),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text('$deductionPercentage% of total',
                                                style: TextStyle(fontSize: 12, color: Colors.orange[600]),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Flexible(
                                          flex: 1,
                                          child: Text('-\$${deductionAmount.toStringAsFixed(2)}',
                                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.orange[800]),
                                            textAlign: TextAlign.right,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Caregiver Receives - FIXED OVERFLOW
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: green.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: green.withOpacity(0.3))),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text('Caregiver Receives',
                                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: green),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Flexible(
                                          child: Text('\$${netAmount.toStringAsFixed(2)}',
                                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: green),
                                            textAlign: TextAlign.right,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
                            const SizedBox(height: 24),
                            
                            // Platform Fee Notice
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.blue)),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, color: Colors.blue[700], size: 24),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Platform Fee: $deductionPercentage%', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blue[800])),
                                        const SizedBox(height: 4),
                                        Text('This fee covers platform maintenance, secure payments, and 24/7 support.', 
                                          style: TextStyle(fontSize: 12, color: Colors.blue[700]),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 32),
                    
                    // Payment Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Payment of \$${totalAmount.toStringAsFixed(2)} processed successfully!'),
                              backgroundColor: green,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pink,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 4,
                        ),
                        child: const Text('Proceed to Payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _endServiceAndRate() async {
    double rating = 5.0;
    final commentController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('End Service & Rate Caregiver', textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setStateDialog) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Thank you for using our service!\nPlease rate your caregiver:'),
                const SizedBox(height: 20),
                FittedBox(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (i) => IconButton(
                      iconSize: 48,
                      onPressed: () => setStateDialog(() => rating = i + 1.0),
                      icon: Icon(i < rating ? Icons.star : Icons.star_border, color: Colors.amber, size: 48),
                    )),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: commentController,
                  maxLines: 4,
                  decoration: InputDecoration(hintText: 'Your feedback (optional)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: pink),
            onPressed: () async {
              await _firestore.collection('ratings').add({
                'fromUserId': _currentUserId,
                'fromUserRole': 'patient',
                'fromUserName': _currentUserName,
                'fromUserPhotoUrl': _currentUserPhoto,
                'toUserId': _caregiver!.caregiverId,
                'toUserRole': 'caregiver',
                'toUserName': '${_caregiver!.firstName} ${_caregiver!.lastName}',
                'toUserPhotoUrl': _caregiver!.profilePhotoUrl,
                'rating': rating,
                'comment': commentController.text.trim(),
                'isAnonymous': false,
                'createdAt': FieldValue.serverTimestamp(),
              });

              // Update assignment status to completed
              final assignmentSnap = await _firestore
                  .collection('caregiver_assignments')
                  .where('patientId', isEqualTo: _currentUserId)
                  .where('caregiverId', isEqualTo: _caregiver!.caregiverId)
                  .get();
              for (var doc in assignmentSnap.docs) {
                await doc.reference.update({'status': 'completed'});
              }

              Navigator.pop(context, true);
            },
            child: const Text('Submit & End Service', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Service ended. Thank you for your rating!'), backgroundColor: green),
      );
      Navigator.pop(context);
    }
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 100, 20, 30),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFFEC407A), Color(0xFFF8BBD0)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SingleChildScrollView(
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white, width: 3)),
                  child: _caregiver?.profilePhotoUrl != null && _caregiver!.profilePhotoUrl!.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: Image.network(_caregiver!.profilePhotoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _buildInitials()),
                        )
                      : _buildInitials(),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_caregiver != null ? '${_caregiver!.firstName} ${_caregiver!.lastName}' : 'Loading...', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text('${_caregiver?.experienceYears ?? 0}+ years experience', style: const TextStyle(fontSize: 16, color: Colors.white70)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                        child: Text('\$${_caregiver?.hourlyRate ?? 0}/hour', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _makePhoneCall,
                    icon: const Icon(Icons.phone, size: 20),
                    label: const Text('Call'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: pink,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.message, size: 20),
                    label: const Text('Message'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: pink,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Payment Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _showPaymentModal,
                icon: const Icon(Icons.payment, color: Colors.white),
                label: const Text('Make Payment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitials() {
    return Center(
      child: Text(
        _caregiver != null ? '${_caregiver!.firstName[0]}${_caregiver!.lastName[0]}' : 'CG',
        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }

  Widget _buildInfoSection(String title, Widget content) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
          const SizedBox(height: 8),
          content,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: Colors.grey[600]),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value.isNotEmpty ? value : 'Not provided', style: const TextStyle(fontSize: 14, color: Colors.black87, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkills() {
    if (_caregiver?.skills.isEmpty ?? true) {
      return const Text('No skills listed', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic));
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _caregiver!.skills.map((skill) => Chip(label: Text(skill, style: const TextStyle(fontSize: 12)), backgroundColor: pink.withOpacity(0.1), padding: const EdgeInsets.symmetric(horizontal: 8))).toList(),
    );
  }

  Widget _buildLanguages() {
    if (_caregiver?.languages.isEmpty ?? true) {
      return const Text('No languages listed', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic));
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _caregiver!.languages.map((language) => Chip(label: Text(language, style: const TextStyle(fontSize: 12)), backgroundColor: blue.withOpacity(0.1), padding: const EdgeInsets.symmetric(horizontal: 8))).toList(),
    );
  }

  Widget _buildCertifications() {
    if (_caregiver?.certifications.isEmpty ?? true) {
      return const Text('No certifications listed', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic));
    }
    return Column(
      children: _caregiver!.certifications.map((cert) => ListTile(
        leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: green.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Icon(Icons.verified, color: green, size: 20)),
        title: Text(cert.name, style: const TextStyle(fontWeight: FontWeight.w500)),
        trailing: cert.imageUrl.isNotEmpty ? IconButton(onPressed: () => _showCertificationImage(cert.imageUrl, cert.name), icon: Icon(Icons.visibility, color: blue)) : null,
        onTap: cert.imageUrl.isNotEmpty ? () => _showCertificationImage(cert.imageUrl, cert.name) : null,
      )).toList(),
    );
  }

  Widget _buildBio() {
    if (_caregiver?.bio.isEmpty ?? true) {
      return const Text('No bio provided', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_caregiver!.bio, style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.4), maxLines: _isExpanded ? null : 3, overflow: _isExpanded ? null : TextOverflow.ellipsis),
        if (_caregiver!.bio.length > 150)
          TextButton(onPressed: () => setState(() => _isExpanded = !_isExpanded), child: Text(_isExpanded ? 'Show less' : 'Read more', style: TextStyle(color: pink, fontWeight: FontWeight.w600))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: pink))
          : _caregiver == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 16),
                      const Text('No caregiver assigned', style: TextStyle(fontSize: 18, color: Colors.grey)),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(backgroundColor: pink, foregroundColor: Colors.white),
                        child: const Text('Go Back'),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Container(
                      child: Stack(
                        children: [
                          _buildHeader(),
                          Positioned(
                            top: MediaQuery.of(context).padding.top,
                            left: 0,
                            child: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildInfoSection('Contact Information', Column(children: [
                              _buildInfoRow('Email', _caregiver!.email, icon: Icons.email),
                              _buildInfoRow('Phone', _caregiver!.phone, icon: Icons.phone),
                            ])),
                            _buildInfoSection('Professional Information', Column(children: [
                              _buildInfoRow('License Number', _caregiver!.licenseNumber, icon: Icons.badge),
                              _buildInfoRow('Available Hours/Week', '${_caregiver!.availableHoursPerWeek} hours', icon: Icons.access_time),
                              _buildInfoRow('Experience', '${_caregiver!.experienceYears} years', icon: Icons.work),
                            ])),
                            _buildInfoSection('About Me', _buildBio()),
                            _buildInfoSection('Skills & Specialties', _buildSkills()),
                            _buildInfoSection('Languages', _buildLanguages()),
                            if (_caregiver!.education.isNotEmpty) _buildInfoSection('Education', Text(_caregiver!.education, style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.4))),
                            if (_caregiver!.employmentHistory.isNotEmpty) _buildInfoSection('Employment History', Text(_caregiver!.employmentHistory, style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.4))),
                            if (_caregiver!.otherExperience.isNotEmpty) _buildInfoSection('Other Experience', Text(_caregiver!.otherExperience, style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.4))),
                            _buildInfoSection('Certifications', _buildCertifications()),
                            const SizedBox(height: 40),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _endServiceAndRate,
                                icon: const Icon(Icons.stop_circle, color: Colors.white),
                                label: const Text('End Service & Rate Caregiver', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red[600],
                                  padding: const EdgeInsets.symmetric(vertical: 18),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  elevation: 8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}