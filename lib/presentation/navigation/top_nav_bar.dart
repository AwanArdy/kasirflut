import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../data/local/app_database.dart';
import '../../logic/auth/auth_cubit.dart';
import '../../logic/catalog/catalog_cubit.dart';
import '../../logic/shift/shift_cubit.dart';
import '../../logic/update/update_cubit.dart';
import '../../utils/currency_formatter.dart';
import '../widgets/offline_queue_modal.dart';
import '../widgets/settings_modal.dart';
import '../widgets/shift_modals.dart';
import '../widgets/shift_report_modal.dart';

class TopNavBar extends StatelessWidget {
  final int activeTabIndex;
  final ValueChanged<int> onTabChanged;

  const TopNavBar({
    super.key,
    this.activeTabIndex = 0,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;
    final outletName = authState is AuthAuthenticated
        ? authState.session.outletName
        : 'Outlet Utama';
    final cashierName = authState is AuthAuthenticated
        ? authState.session.userName
        : 'Kasir';

    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.96),
        border: const Border(
          bottom: BorderSide(color: AppColors.surfaceContainerHigh, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          // Brand Logo (Tanpa background & ukuran lebih besar)
          Tooltip(
            message: 'TERATUR POS',
            child: SizedBox(
              width: 44,
              height: 44,
              child: SvgPicture.asset(
                'lib/assets/logo.svg',
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Status Pills (Outlet, Shift, Sync)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _StatusPill(
                    backgroundColor: AppColors.surfaceContainerLow,
                    icon: Icons.store_rounded,
                    iconColor: AppColors.primary,
                    text: outletName,
                    textColor: AppColors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  const SizedBox(width: 8),
                  BlocBuilder<ShiftCubit, ShiftState>(
                    builder: (context, state) {
                      if (state is ShiftActive) {
                        return _StatusPill(
                          backgroundColor: AppColors.surfaceContainer,
                          leadingDotColor: AppColors.primaryStrong,
                          text:
                              'Shift Aktif • Kas: ${formatRupiah(state.session.expectedCashIdr)}',
                          textColor: AppColors.primaryStrong,
                          fontWeight: FontWeight.w600,
                        );
                      }
                      return _StatusPill(
                        backgroundColor: AppColors.warningBg,
                        icon: Icons.schedule_rounded,
                        iconColor: AppColors.warningText,
                        text: 'Shift Belum Dibuka',
                        textColor: AppColors.warningText,
                        fontWeight: FontWeight.w600,
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  FutureBuilder<int>(
                    future: AppDatabase.instance.getPendingTransactionCount(),
                    builder: (context, snapshot) {
                      final pendingCount = snapshot.data ?? 0;
                      final hasPending = pendingCount > 0;
                      return InkWell(
                        onTap: () => showOfflineQueueModal(context),
                        borderRadius: BorderRadius.circular(999),
                        child: _StatusPill(
                          backgroundColor: hasPending
                              ? AppColors.warningBg
                              : AppColors.surfaceContainerLow,
                          icon: hasPending
                              ? Icons.cloud_off_rounded
                              : Icons.cloud_done_rounded,
                          iconColor: hasPending
                              ? AppColors.warningText
                              : AppColors.primaryStrong,
                          text: hasPending
                              ? 'Offline ($pendingCount) • Antre Sync'
                              : 'Tersinkron',
                          textColor: hasPending
                              ? AppColors.warningText
                              : AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Toggle SPA: Kasir POS & Riwayat Transaksi (Icon Only)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _IconToggleSegment(
                  icon: Icons.point_of_sale_rounded,
                  tooltip: 'Kasir POS',
                  isActive: activeTabIndex == 0,
                  onTap: () => onTabChanged(0),
                ),
                const SizedBox(width: 4),
                _IconToggleSegment(
                  icon: Icons.history_rounded,
                  tooltip: 'Riwayat Transaksi',
                  isActive: activeTabIndex == 1,
                  onTap: () => onTabChanged(1),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Dropdown Kelola Shift (Sejajar lurus di bawah tombol Shift)
          BlocBuilder<ShiftCubit, ShiftState>(
            builder: (context, shiftState) {
              if (shiftState is ShiftActive) {
                final session = shiftState.session;
                return MenuAnchor(
                  alignmentOffset: const Offset(0, 6),
                  style: MenuStyle(
                    backgroundColor:
                        const WidgetStatePropertyAll(AppColors.surface),
                    surfaceTintColor:
                        const WidgetStatePropertyAll(Colors.transparent),
                    elevation: const WidgetStatePropertyAll(8),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(vertical: 6),
                    ),
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.outlineVariant),
                      ),
                    ),
                  ),
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () {
                        showShiftReportModal(
                          context,
                          shift: session,
                          startingCashIdr: session.startingCashIdr,
                          shiftName: session.shiftName == 'evening'
                              ? 'Shift Sore / Malam'
                              : 'Shift Pagi',
                          openedAt: session.openedAt.toLocal(),
                          defaultReportZ: false,
                          lockReportType: true,
                        );
                      },
                      style: MenuItemButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.analytics_rounded,
                              size: 18,
                              color: AppColors.primaryStrong,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Laporan X (Audit)',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Cek kas berjalan tanpa tutup shift',
                                style: AppTypography.labelXs.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(
                      height: 8,
                      thickness: 1,
                      color: AppColors.surfaceContainerHigh,
                    ),
                    MenuItemButton(
                      onPressed: () => showCloseShiftDialog(context, session),
                      style: MenuItemButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.dangerBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.lock_clock_rounded,
                              size: 18,
                              color: AppColors.errorStrong,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Tutup Shift',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.errorStrong,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Rekonsiliasi kas & cetak Laporan Z',
                                style: AppTypography.labelXs.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  builder: (context, controller, child) {
                    return Tooltip(
                      message: 'Kelola Shift & Laporan',
                      child: Material(
                        color: controller.isOpen
                            ? AppColors.primaryContainer
                            : AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          onTap: () {
                            if (controller.isOpen) {
                              controller.close();
                            } else {
                              controller.open();
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          hoverColor: AppColors.surfaceContainerHigh,
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: controller.isOpen
                                    ? AppColors.primary
                                    : AppColors.outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.assignment_turned_in_rounded,
                                  size: 18,
                                  color: AppColors.primaryStrong,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Shift',
                                  style: AppTypography.labelMd.copyWith(
                                    color: controller.isOpen
                                        ? AppColors.onPrimaryContainer
                                        : AppColors.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  controller.isOpen
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: controller.isOpen
                                      ? AppColors.onPrimaryContainer
                                      : AppColors.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              }

              return _NavIconButton(
                icon: Icons.lock_open_rounded,
                tooltip: 'Buka Shift Kasir',
                iconColor: AppColors.primaryStrong,
                onTap: () => showOpenShiftDialog(context),
              );
            },
          ),
          const SizedBox(width: 8),

          // Refresh Menu (Icon Only)
          _NavIconButton(
            icon: Icons.sync_rounded,
            tooltip: 'Muat Ulang Menu',
            onTap: () => context.read<CatalogCubit>().fetchCatalog(),
          ),
          const SizedBox(width: 8),

          // Cashier Badge
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: AppColors.primaryContainer,
                  child: Text(
                    cashierName.isNotEmpty
                        ? cashierName[0].toUpperCase()
                        : 'K',
                    style: AppTypography.labelXs.copyWith(
                      color: AppColors.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  cashierName,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Settings + Update Badge
          BlocBuilder<UpdateCubit, UpdateState>(
            builder: (context, updateState) {
              final hasUpdate = updateState is UpdateAvailable;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  _NavIconButton(
                    icon: Icons.settings_rounded,
                    tooltip: 'Pengaturan',
                    onTap: () => showSettingsModal(context),
                  ),
                  if (hasUpdate)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.surface,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final Color backgroundColor;
  final IconData? icon;
  final Color? iconColor;
  final Color? leadingDotColor;
  final String text;
  final Color textColor;
  final FontWeight fontWeight;

  const _StatusPill({
    required this.backgroundColor,
    this.icon,
    this.iconColor,
    this.leadingDotColor,
    required this.text,
    required this.textColor,
    this.fontWeight = FontWeight.w500,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingDotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: leadingDotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: AppTypography.labelSm.copyWith(
              color: textColor,
              fontWeight: fontWeight,
            ),
          ),
        ],
      ),
    );
  }
}

class _IconToggleSegment extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isActive;
  final VoidCallback onTap;

  const _IconToggleSegment({
    required this.icon,
    required this.tooltip,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isActive ? AppColors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          hoverColor: isActive
              ? AppColors.primaryContainer
              : AppColors.surfaceContainerHigh,
          child: SizedBox(
            width: 36,
            height: 30,
            child: Icon(
              icon,
              size: 19,
              color: isActive
                  ? AppColors.onPrimaryContainer
                  : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color? iconColor;
  final VoidCallback onTap;

  const _NavIconButton({
    required this.icon,
    required this.tooltip,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          hoverColor: AppColors.surfaceContainerHigh,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Icon(
              icon,
              color: iconColor ?? AppColors.onSurfaceVariant,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}
