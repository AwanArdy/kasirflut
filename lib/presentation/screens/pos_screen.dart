import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/constants/app_colors.dart';
import '../../core/sync/sync_service.dart';
import '../../logic/auth/auth_cubit.dart';
import '../../logic/cart/cart_cubit.dart';
import '../../logic/catalog/catalog_cubit.dart';
import '../../logic/checkout/checkout_cubit.dart';
import '../../logic/shift/shift_cubit.dart';
import '../../logic/update/update_cubit.dart';
import '../../utils/currency_formatter.dart';
import '../navigation/top_nav_bar.dart';
import '../widgets/menu_grid_widget.dart';
import '../widgets/order_sidebar_widget.dart';
import '../widgets/payment_modal.dart';
import '../widgets/settings_modal.dart';
import '../widgets/shift_modals.dart';
import '../widgets/shift_report_modal.dart';
import '../widgets/update_dialog.dart';
import 'transaction_history_screen.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  bool _isUpdateDialogOpen = false;
  int _activeTabIndex = 0; // 0 = Kasir POS, 1 = Riwayat Transaksi

  void _maybeShowUpdateDialog(UpdateState state) {
    if (_isUpdateDialogOpen) return;
    if (state is UpdateAvailable && state.showDialogPrompt) {
      _isUpdateDialogOpen = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => UpdateDialog(
          release: state.release,
          onOpenSettings: () => showSettingsModal(context),
        ),
      ).whenComplete(() {
        if (mounted) {
          _isUpdateDialogOpen = false;
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CatalogCubit>().fetchCatalog();

      // Jika baru saja login dari modal Login + Buka Shift, langsung eksekusi openShift
      final pendingDraft = PendingShiftDraft.consume();
      if (pendingDraft != null) {
        context.read<ShiftCubit>().openShift(
              startingCashIdr: pendingDraft.startingCashIdr,
              shiftName: pendingDraft.shiftName,
              notes: pendingDraft.notes,
            );
      } else {
        context.read<ShiftCubit>().loadActiveShift();
      }

      context.read<SyncService>().startListening(
        onSynced: (result) {
          if (!mounted) return;
          if (result.syncedTransactions > 0 || result.syncedShifts > 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Auto-sync: ${result.syncedTransactions} transaksi offline berhasil dikirim ke server.',
                ),
                backgroundColor: AppColors.primaryStrong,
              ),
            );
            context.read<ShiftCubit>().loadActiveShift(silent: true);
          }
        },
      );

      _maybeShowUpdateDialog(context.read<UpdateCubit>().state);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<UpdateCubit, UpdateState>(
          listener: (context, state) {
            _maybeShowUpdateDialog(state);
          },
        ),
        BlocListener<CheckoutCubit, CheckoutState>(
          listener: (context, state) async {
            if (state is CheckoutSuccess) {
              context.read<CartCubit>().clearCart();
              context.read<ShiftCubit>().loadActiveShift(silent: true);
              await showReceiptModal(context, state.transaction);
              if (context.mounted) {
                context.read<CheckoutCubit>().reset();
              }
            } else if (state is CheckoutError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
              context.read<CheckoutCubit>().reset();
            }
          },
        ),
        BlocListener<ShiftCubit, ShiftState>(
          listener: (context, state) async {
            if (state is ShiftClosedSummary) {
              final s = state.closedShift;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Shift resmi ditutup (${s.status.toUpperCase()}). '
                    'Selisih kas: ${formatRupiah(s.differenceIdr ?? 0)}',
                  ),
                  backgroundColor: AppColors.primaryStrong,
                ),
              );

              // Wajib tampilkan & cetak Laporan Z resmi SETELAH shift benar-benar tutup
              await showShiftReportModal(
                context,
                shift: s,
                startingCashIdr: s.startingCashIdr,
                actualPhysicalCashIdr: s.actualPhysicalCashIdr,
                shiftName: s.shiftName == 'evening'
                    ? 'Shift Sore / Malam'
                    : 'Shift Pagi',
                openedAt: s.openedAt.toLocal(),
                defaultReportZ: true,
                lockReportType: true,
              );

              // Setelah dialog Laporan Z ditutup, baru logout akun kasir
              if (context.mounted) {
                context.read<AuthCubit>().logout();
              }
            } else if (state is ShiftError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: BlocBuilder<ShiftCubit, ShiftState>(
            builder: (context, shiftState) {
              if (shiftState is ShiftLoading) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              // Saat proses cetak Laporan Z pasca-tutup shift berlangsung, tampilkan backdrop blur bersih
              if (shiftState is ShiftClosedSummary) {
                return const PosBlurredBackdrop(
                  child: SizedBox.shrink(),
                );
              }

              // Wajib punya shift aktif; jika belum terbuka tampilkan backdrop POS blur + modal buka shift
              if (shiftState is! ShiftActive) {
                return const PosBlurredBackdrop(
                  child: OpenShiftModalCard(isLoginMode: false),
                );
              }

              return Column(
                children: [
                  TopNavBar(
                    activeTabIndex: _activeTabIndex,
                    onTabChanged: (index) {
                      setState(() => _activeTabIndex = index);
                    },
                  ),
                  Expanded(
                    child: _activeTabIndex == 1
                        ? const TransactionHistoryScreen()
                        : const Row(
                            children: [
                              Expanded(child: MenuGridWidget()),
                              OrderSidebarWidget(),
                            ],
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
