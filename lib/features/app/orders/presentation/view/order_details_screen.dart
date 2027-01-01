import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/price.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/custom_appbar.dart';
import 'package:roboo/core/widgets/skewed_icon_widget.dart';
import 'package:roboo/core/widgets/status_display_widget.dart';
import 'package:roboo/features/app/orders/data/models/order_model.dart';
import 'package:roboo/features/app/orders/presentation/view-model/orders_cubit/orders_cubit.dart';
import 'package:roboo/features/app/orders/presentation/view/widgets/order_item_card_widget.dart';
import 'package:roboo/features/app/orders/presentation/view/widgets/order_status_badge.dart';

class OrderDetailsArgs {
  final int orderId;

  const OrderDetailsArgs({required this.orderId});

  static int? orderIdFrom(Object? args) {
    if (args is OrderDetailsArgs) return args.orderId;
    if (args is int) return args;
    if (args is Map && args['orderId'] is int) {
      return args['orderId'] as int;
    }
    return null;
  }
}

class OrderDetailsScreen extends StatelessWidget {
  static const String routeName = "/order-details";

  final int? orderId;

  const OrderDetailsScreen({super.key, required this.orderId});

  factory OrderDetailsScreen.fromRouteArgs(Object? args) {
    return OrderDetailsScreen(orderId: OrderDetailsArgs.orderIdFrom(args));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getit<OrdersCubit>()..getOrderDetails(orderId),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: CustomAppbar(title: "order_details_title".tr(context)),
        body: BlocBuilder<OrdersCubit, OrdersState>(
          builder: (context, state) {
            return switch (state) {
              OrdersInitial() || OrderDetailsLoading() => StatusDisplayWidget(
                message: "wait".tr(context),
                withAnimation: true,
              ),
              OrderDetailsError(:final errorMsg) => StatusDisplayWidget(
                message: errorMsg.tr(context),
              ),
              OrderDetailsLoaded(:final order) => _OrderDetailsContent(
                order: order,
              ),
              OrdersHistoryLoading() ||
              OrdersHistoryLoaded() ||
              OrdersHistoryEmpty() ||
              OrdersHistoryError() => const SizedBox.shrink(),
            };
          },
        ),
      ),
    );
  }
}

class _OrderDetailsContent extends StatelessWidget {
  final OrderModel order;

  const _OrderDetailsContent({required this.order});

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final status = order.status;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _Header(order: order),
        if (status != null) ...[
          const SizedBox(height: 16),
          _StatusCard(status: status),
        ],
        const SizedBox(height: 24),
        _SectionTitle(
          text: "order_items".tr(context),
          trailing: '${"order_pieces".tr(context)}: ${order.pieceCount}',
        ),
        const SizedBox(height: 12),
        if (order.items.isEmpty)
          StatusDisplayWidget(message: "no_order_items_found".tr(context))
        else
          ...order.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OrderItemCard(item: item, languageCode: languageCode),
            ),
          ),
        const SizedBox(height: 4),
        _TotalCard(total: formatPrice(context, order.totalPrice)),
      ],
    );
  }
}

/// Order number and date next to the status icon, as the list card shows it.
class _Header extends StatelessWidget {
  final OrderModel order;

  const _Header({required this.order});

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final orderDate = order.displayDate;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          SkewedIcon(
            icon: status?.icon ?? Icons.receipt_long_outlined,
            color: status?.color ?? AppColors.primaryColors,
            iconSize: 28,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${"order_label".tr(context)} #${order.id ?? ''}',
                  style: GoogleFonts.cairo(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                if (orderDate.isNotEmpty)
                  Row(
                    children: [
                      const Icon(
                        Icons.event_outlined,
                        size: 14,
                        color: AppColors.textColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        orderDate,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: AppColors.textColor,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (status != null) OrderStatusBadge(status: status, large: true),
        ],
      ),
    );
  }
}

/// Where the order is: four steps from "received" to "delivered", with a line
/// on what happens next. A cancelled order gets a notice instead.
class _StatusCard extends StatelessWidget {
  final OrderStatus status;

  const _StatusCard({required this.status});

  static const _path = [
    OrderStatus.pending,
    OrderStatus.confirmed,
    OrderStatus.shipped,
    OrderStatus.delivered,
  ];

  @override
  Widget build(BuildContext context) {
    final step = status.step;
    final color = status.color;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (step != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < _path.length; i++) ...[
                  Expanded(
                    child: _Step(
                      status: _path[i],
                      done: i < step,
                      current: i == step,
                      activeColor: color,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  step == null ? Icons.info_outline_rounded : status.icon,
                  size: 20,
                  color: color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "order_hint_${status.name}".tr(context),
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One stop on the way, with the line to the next one behind it.
class _Step extends StatelessWidget {
  final OrderStatus status;
  final bool done;
  final bool current;
  final Color activeColor;

  const _Step({
    required this.status,
    required this.done,
    required this.current,
    required this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final reached = done || current;
    final isLast = status == OrderStatus.delivered;
    const inactive = Color(0xFFDDE5E5);

    return Column(
      children: [
        SizedBox(
          // Full width, so the lines reach the neighbouring steps.
          width: double.infinity,
          height: 38,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!isLast)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerEnd,
                    widthFactor: 0.5,
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: done ? activeColor : inactive,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              if (status != OrderStatus.pending)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  child: FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 0.5,
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: reached ? activeColor : inactive,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              Container(
                width: current ? 38 : 30,
                height: current ? 38 : 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: reached ? activeColor : Colors.white,
                  border: Border.all(
                    color: reached ? activeColor : inactive,
                    width: 2,
                  ),
                  boxShadow: current
                      ? [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.35),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  done ? Icons.check_rounded : status.icon,
                  size: current ? 20 : 16,
                  color: reached ? Colors.white : AppColors.textColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          status.labelKey.tr(context),
          textAlign: TextAlign.center,
          maxLines: 2,
          style: GoogleFonts.cairo(
            fontSize: 11,
            height: 1.3,
            fontWeight: reached ? FontWeight.bold : FontWeight.w500,
            color: reached ? Colors.black87 : AppColors.textColor,
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final String trailing;

  const _SectionTitle({required this.text, required this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          text,
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const Spacer(),
        Text(
          trailing,
          style: GoogleFonts.cairo(fontSize: 13, color: AppColors.textColor),
        ),
      ],
    );
  }
}

/// The order total, in the app's teal, at the end of the items.
class _TotalCard extends StatelessWidget {
  final String total;

  const _TotalCard({required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.primaryColors,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: AppColors.primaryTwoColors,
            blurRadius: 0,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Text(
            "order_total".tr(context),
            style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              alignment: AlignmentDirectional.centerEnd,
              fit: BoxFit.scaleDown,
              child: Text(
                total,
                style: GoogleFonts.cairo(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
