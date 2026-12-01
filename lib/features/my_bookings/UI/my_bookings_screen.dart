import 'package:booking/core/di/app_constants.dart';
import 'package:booking/core/di/local_storage.dart';
import 'package:booking/core/di/service_locator.dart';
import 'package:booking/core/di/user_session_service.dart';
import 'package:booking/core/networking/api_constants.dart';
import 'package:booking/core/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final UserSessionService _userSessionService = UserSessionService();
  final Dio _dio = Dio(BaseOptions(baseUrl: ApiConstants.baseUrl));

  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _bookings = [];

  final Set<dynamic> _cancellingIds = {};

  @override
  void initState() {
    super.initState();
    _loadMyBookings();
  }

  Future<Options> _authOptions() async {
    final token = await getIt<LocalStorage>().getString(AppConstants.token);

    return Options(
      headers: {
        'apikey': ApiConstants.publishableKey,
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
    );
  }

  // Handle API error messages safely
  String _getErrorMessage(DioException e, String fallback) {
    final data = e.response?.data;

    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }

    return fallback;
  }

  Future<void> _loadMyBookings() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final uid = await _userSessionService.getUserUid();

      if (uid == null || uid.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Please login again to view your bookings.';
        });
        return;
      }

      final options = await _authOptions();

      final response = await _dio.get(
        ApiConstants.bookings,
        queryParameters: {
          'user_id': 'eq.$uid',
          'order': 'booking_date.desc,start_time.desc',
        },
        options: options,
      );

      final dynamic rawData = response.data;

      final List<Map<String, dynamic>> parsedList = [];

      if (rawData is Iterable) {
        for (final item in rawData) {
          if (item is Map) {
            parsedList.add(Map<String, dynamic>.from(item));
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _bookings = parsedList;
        _isLoading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = _getErrorMessage(
          e,
          'Failed to load bookings.',
        );
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Something went wrong while loading bookings.';
      });
    }
  }

  Future<void> _cancelBooking(Map<String, dynamic> booking) async {
    final id = booking['id'];

    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text(
          'Cancel Booking',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        content: const Text(
          'Are you sure you want to cancel this booking?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Keep',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Cancel Booking',
              style: TextStyle(
                color: AppTheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancellingIds.add(id));

    try {
      final options = await _authOptions();

      await _dio.patch(
        ApiConstants.bookings,
        queryParameters: {'id': 'eq.$id'},
        data: {'status': 'cancelled'},
        options: options,
      );

      if (!mounted) return;

      setState(() {
        _bookings = _bookings.map((item) {
          if (item['id'] == id) {
            return <String, dynamic>{
              ...item,
              'status': 'cancelled',
            };
          }

          return item;
        }).toList();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Booking cancelled.'),
          backgroundColor: AppTheme.success,
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _getErrorMessage(
              e,
              'Failed to cancel booking.',
            ),
          ),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _cancellingIds.remove(id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'My Bookings',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppTheme.accent,
                ),
              )
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton(
                            onPressed: _loadMyBookings,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _bookings.isEmpty
                    ? const Center(
                        child: Text(
                          'You have no bookings yet.',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 15,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: AppTheme.accent,
                        backgroundColor: AppTheme.surface,
                        onRefresh: _loadMyBookings,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _bookings.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final b = _bookings[index];
                            final id = b['id'];

                            final status =
                                (b['status'] ?? 'confirmed').toString();

                            final isCancelled =
                                status.toLowerCase() == 'cancelled';

                            final isCancelling = _cancellingIds.contains(id);

                            final date = b['booking_date']?.toString() ?? '-';

                            final start = b['start_time']?.toString() ?? '';

                            final end = b['end_time']?.toString() ?? '';

                            final guests = b['guest_count']?.toString() ?? '-';

                            final price = b['total_price']?.toString() ?? '-';

                            final title = b['event_type']?.toString() ??
                                'Venue #${b['venue_id'] ?? ''}';

                            return Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppTheme.border,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: const TextStyle(
                                            color: AppTheme.textPrimary,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isCancelled
                                              ? AppTheme.error.withOpacity(0.15)
                                              : AppTheme.accent
                                                  .withOpacity(0.15),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          status.toUpperCase(),
                                          style: TextStyle(
                                            color: isCancelled
                                                ? AppTheme.error
                                                : AppTheme.accent,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Date: $date',
                                    style: const TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  if (start.isNotEmpty || end.isNotEmpty)
                                    Text(
                                      'Time: $start - $end',
                                      style: const TextStyle(
                                        color: AppTheme.textSecondary,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  Text(
                                    'Guests: $guests  •  Total: $price',
                                    style: const TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  if (!isCancelled) ...[
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppTheme.error,
                                          side: const BorderSide(
                                            color: AppTheme.error,
                                          ),
                                        ),
                                        onPressed: isCancelling
                                            ? null
                                            : () => _cancelBooking(b),
                                        child: isCancelling
                                            ? const SizedBox(
                                                height: 18,
                                                width: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: AppTheme.error,
                                                ),
                                              )
                                            : const Text(
                                                'Cancel Booking',
                                              ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}
