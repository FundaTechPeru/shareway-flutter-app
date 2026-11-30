import 'package:flutter/material.dart';

import 'auth/presentation/session_gate.dart';
import 'driver/presentation/driver_controller.dart';
import 'passenger/presentation/passenger_shell.dart';
import 'passenger/presentation/views/booking/boarding_code_screen.dart';
import 'passenger/presentation/views/booking/booking_detail_screen.dart';
import 'passenger/presentation/views/booking/booking_success_screen.dart';
import 'passenger/presentation/views/booking/cancel_booking_screen.dart';
import 'passenger/presentation/views/booking/confirm_booking_screen.dart';
import 'passenger/presentation/views/booking/payment_methods_screen.dart';
import 'passenger/presentation/views/booking/rate_trip_screen.dart';
import 'passenger/presentation/views/booking/trip_receipt_screen.dart';
import 'passenger/presentation/views/driver/driver_profile_screen.dart';
import 'passenger/presentation/views/emergency/emergency_alert_screen.dart';
import 'passenger/presentation/views/emergency/expired_link_screen.dart';
import 'passenger/presentation/views/emergency/live_tracking_screen.dart';
import 'passenger/presentation/views/profile/blocked_users_screen.dart';
import 'passenger/presentation/views/profile/edit_profile_screen.dart';
import 'passenger/presentation/views/profile/emergency_contacts_screen.dart';
import 'passenger/presentation/views/profile/settings_screen.dart';
import 'passenger/presentation/views/search/search_results_screen.dart';
import 'passenger/presentation/views/search/search_trip_screen.dart';
import 'passenger/presentation/views/search/trip_detail_screen.dart';
import 'passenger/presentation/views/trip/live_trip_screen.dart';
import 'passenger/presentation/views/trip/share_location_screen.dart';
import 'passenger/presentation/views/trips/past_trip_detail_screen.dart';
import 'passenger/presentation/views/trips/recurring_trip_form_screen.dart';

/// Named routes of the app. Every `pushNamed` target must be listed here.
///
/// [PassengerShell.routeName] goes back through the [SessionGate] (without the
/// splash) so the session stays the root route even after
/// `pushNamedAndRemoveUntil`.
Map<String, WidgetBuilder> buildAppRoutes({
  required DriverController driverController,
}) => {
  PassengerShell.routeName: (context) => SessionGate(
    driverController: driverController,
    showSplash: false,
    initialPassengerTab:
        (ModalRoute.of(context)?.settings.arguments as int?) ?? 0,
  ),
  SearchTripScreen.routeName: (_) => const SearchTripScreen(),
  SearchResultsScreen.routeName: (_) => const SearchResultsScreen(),
  TripDetailScreen.routeName: (_) => const TripDetailScreen(),
  ConfirmBookingScreen.routeName: (_) => const ConfirmBookingScreen(),
  BookingSuccessScreen.routeName: (_) => const BookingSuccessScreen(),
  PaymentMethodsScreen.routeName: (_) => const PaymentMethodsScreen(),
  CancelBookingScreen.routeName: (_) => const CancelBookingScreen(),
  RateTripScreen.routeName: (_) => const RateTripScreen(),
  TripReceiptScreen.routeName: (_) => const TripReceiptScreen(),
  BookingDetailScreen.routeName: (_) => const BookingDetailScreen(),
  BoardingCodeScreen.routeName: (_) => const BoardingCodeScreen(),
  DriverProfileScreen.routeName: (_) => const DriverProfileScreen(),
  LiveTripScreen.routeName: (_) => const LiveTripScreen(),
  ShareLocationScreen.routeName: (_) => const ShareLocationScreen(),
  RecurringTripFormScreen.routeName: (_) => const RecurringTripFormScreen(),
  PastTripDetailScreen.routeName: (_) => const PastTripDetailScreen(),
  BlockedUsersScreen.routeName: (_) => const BlockedUsersScreen(),
  EmergencyContactsScreen.routeName: (_) => const EmergencyContactsScreen(),
  EditProfileScreen.routeName: (_) => const EditProfileScreen(),
  SettingsScreen.routeName: (_) => const SettingsScreen(),
  LiveTrackingScreen.routeName: (_) => const LiveTrackingScreen(),
  EmergencyAlertScreen.routeName: (_) => const EmergencyAlertScreen(),
  ExpiredLinkScreen.routeName: (_) => const ExpiredLinkScreen(),
};
