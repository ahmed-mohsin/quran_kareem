import 'package:flutter/material.dart';

import '../theme/app_colors_extension.dart';

/// عنصر أيقونة فرعية يظهر ضمن القائمة العائمة فوق الأيقونة الرئيسية
@immutable
class SubActionIconItem {
  const SubActionIconItem({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
}

/// بيانات زر رئيسي في شريط الأدوات يفتح فوقه مجموعة من الأيقونات الفرعية عند الضغط عليه
@immutable
class ExpandableActionGroup {
  const ExpandableActionGroup({
    required this.id,
    required this.icon,
    required this.tooltip,
    required this.subIcons,
  });

  final String id;
  final IconData icon;
  final String tooltip;
  final List<SubActionIconItem> subIcons;
}

/// شريط أيقونات تفاعلي: عند الضغط على أي أيقونة فيه، تنبثق فوقها مباشرة مجموعة من الأيقونات الفرعية
class AnchoredSubIconsBar extends StatefulWidget {
  const AnchoredSubIconsBar({
    super.key,
    required this.groups,
    this.leadingWidget,
    this.trailingWidget,
  });

  final List<ExpandableActionGroup> groups;
  final Widget? leadingWidget;
  final Widget? trailingWidget;

  @override
  State<AnchoredSubIconsBar> createState() => _AnchoredSubIconsBarState();
}

class _AnchoredSubIconsBarState extends State<AnchoredSubIconsBar> {
  final Object _tapRegionGroupId = Object();
  String? _openGroupId;

  void _toggleGroup(String id) {
    setState(() {
      _openGroupId = _openGroupId == id ? null : id;
    });
  }

  void _closeAll() {
    if (_openGroupId == null) return;
    setState(() => _openGroupId = null);
  }

  @override
  Widget build(BuildContext context) {
    return TapRegion(
      groupId: _tapRegionGroupId,
      onTapOutside: (_) => _closeAll(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.leadingWidget != null) ...[
            widget.leadingWidget!,
            const SizedBox(width: 6),
          ],
          for (int i = 0; i < widget.groups.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            _AnchoredGroupButton(
              tapRegionGroupId: _tapRegionGroupId,
              group: widget.groups[i],
              isOpen: _openGroupId == widget.groups[i].id,
              onToggle: () => _toggleGroup(widget.groups[i].id),
              onClose: _closeAll,
            ),
          ],
          if (widget.trailingWidget != null) ...[
            const SizedBox(width: 6),
            widget.trailingWidget!,
          ],
        ],
      ),
    );
  }
}

class _AnchoredGroupButton extends StatefulWidget {
  const _AnchoredGroupButton({
    required this.tapRegionGroupId,
    required this.group,
    required this.isOpen,
    required this.onToggle,
    required this.onClose,
  });

  final Object tapRegionGroupId;
  final ExpandableActionGroup group;
  final bool isOpen;
  final VoidCallback onToggle;
  final VoidCallback onClose;

  @override
  State<_AnchoredGroupButton> createState() => _AnchoredGroupButtonState();
}

class _AnchoredGroupButtonState extends State<_AnchoredGroupButton> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _portalController = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    if (widget.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.isOpen && !_portalController.isShowing) {
          _portalController.show();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant _AnchoredGroupButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen != oldWidget.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.isOpen && !_portalController.isShowing) {
          _portalController.show();
        } else if (!widget.isOpen && _portalController.isShowing) {
          _portalController.hide();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (overlayContext) {
          final targetBox = context.findRenderObject() as RenderBox?;
          final overlayBox =
              Overlay.maybeOf(overlayContext)?.context.findRenderObject()
                  as RenderBox?;
          final screenWidth =
              overlayBox?.size.width ?? MediaQuery.sizeOf(overlayContext).width;

          final itemCount = widget.group.subIcons.length;
          // عرض تقريبي دقيق للفقاعة: (٣٦ للزر + ٤ فراغ) × العدد + ١٦ هامش أفقي
          final estimatedBubbleWidth = (itemCount * 40.0) + 16.0;
          double dxShift = 0.0;

          if (targetBox != null && targetBox.hasSize) {
            final buttonCenter = targetBox.localToGlobal(
              Offset(targetBox.size.width / 2, 0),
              ancestor: overlayBox,
            );
            final halfWidth = estimatedBubbleWidth / 2;
            const margin = 12.0;
            if (buttonCenter.dx - halfWidth < margin) {
              dxShift = margin - (buttonCenter.dx - halfWidth);
            } else if (buttonCenter.dx + halfWidth > screenWidth - margin) {
              dxShift = (screenWidth - margin) - (buttonCenter.dx + halfWidth);
            }
          }

          return Stack(
            children: [
              CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topCenter,
                followerAnchor: Alignment.bottomCenter,
                offset: Offset(dxShift, -10),
                child: TapRegion(
                  groupId: widget.tapRegionGroupId,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.82, end: 1.0),
                    duration: const Duration(milliseconds: 190),
                    curve: Curves.easeOutBack,
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: value,
                          alignment: Alignment.bottomCenter,
                          child: child,
                        ),
                      );
                    },
                    child: _FloatingSubIconsBubble(
                      items: widget.group.subIcons,
                      pointerOffsetX: -dxShift,
                      onItemSelected: (item) {
                        item.onTap?.call();
                        widget.onClose();
                      },
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: Tooltip(
          message: widget.group.tooltip,
          child: Material(
            color: widget.isOpen ? customColors.pillBg : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: ValueKey('action_group_${widget.group.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: widget.onToggle,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: widget.isOpen
                        ? customColors.navActive
                        : Colors.transparent,
                  ),
                ),
                child: Icon(
                  widget.group.icon,
                  size: 21,
                  color: widget.isOpen
                      ? customColors.navActive
                      : customColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// الفقاعة العائمة التي تعرض مجموعة الأيقونات الفرعية فوق الزر مباشرة
class _FloatingSubIconsBubble extends StatelessWidget {
  const _FloatingSubIconsBubble({
    required this.items,
    required this.onItemSelected,
    this.pointerOffsetX = 0.0,
  });

  final List<SubActionIconItem> items;
  final ValueChanged<SubActionIconItem> onItemSelected;
  final double pointerOffsetX;

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: customColors.cardElevatedBg,
          elevation: 8,
          shadowColor: customColors.shadowColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: customColors.navActive.withValues(alpha: 0.45),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Tooltip(
                    message: items[i].tooltip,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onItemSelected(items[i]),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: customColors.chipBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: customColors.cardBorder),
                        ),
                        child: Icon(
                          items[i].icon,
                          size: 18,
                          color: customColors.navActive,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(pointerOffsetX, 0),
          child: CustomPaint(
            size: const Size(14, 7),
            painter: _BubblePointerPainter(
              fillColor: customColors.cardElevatedBg,
              borderColor: customColors.navActive.withValues(alpha: 0.45),
            ),
          ),
        ),
      ],
    );
  }
}

class _BubblePointerPainter extends CustomPainter {
  const _BubblePointerPainter({
    required this.fillColor,
    required this.borderColor,
  });

  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();

    canvas.drawPath(path, Paint()..color = fillColor);
    final borderPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);
    canvas.drawPath(
      borderPath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _BubblePointerPainter oldDelegate) {
    return fillColor != oldDelegate.fillColor ||
        borderColor != oldDelegate.borderColor;
  }
}
