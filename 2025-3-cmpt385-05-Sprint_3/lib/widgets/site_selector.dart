import 'package:flutter/material.dart';
import '../models/site_model.dart';
import '../services/site_service.dart';

class SiteSelector extends StatefulWidget {
  const SiteSelector({super.key});

  @override
  State<SiteSelector> createState() => _SiteSelectorState();
}

class _SiteSelectorState extends State<SiteSelector> {
  final SiteService _siteService = SiteService();
  String? _selectedSiteId;
  String _selectedSiteName = 'Select Site';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSelectedSite();
  }

  Future<void> _loadSelectedSite() async {
    final siteId = await _siteService.getSelectedSiteId();
    if (mounted) {
      setState(() {
        _selectedSiteId = siteId;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(12.0),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return StreamBuilder<List<Site>>(
      stream: _siteService.getSites(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }

        final sites = snapshot.data!;
        if (sites.isEmpty) {
          return const SizedBox.shrink();
        }

        // Find selected site name
        if (_selectedSiteId != null) {
          final site = sites.where((s) => s.id == _selectedSiteId).firstOrNull;
          if (site != null) {
            _selectedSiteName = site.name;
          } else {
            _selectedSiteName = 'Select Site';
          }
        }

        final colorScheme = Theme.of(context).colorScheme;

        return PopupMenuButton<String>(
          tooltip: 'Select Site',
          onSelected: (String newValue) async {
            setState(() {
              _selectedSiteId = newValue;
            });
            await _siteService.setSelectedSiteId(newValue);
          },
          itemBuilder: (BuildContext context) {
            return sites.map((Site site) {
              return PopupMenuItem<String>(
                value: site.id,
                child: Row(
                  children: [
                    if (site.id == _selectedSiteId)
                      Icon(Icons.check, color: colorScheme.primary, size: 18)
                    else
                      const SizedBox(width: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        site.name,
                        style: TextStyle(
                          fontWeight: site.id == _selectedSiteId
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList();
          },
          offset: const Offset(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 260, minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withOpacity(0.3),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colorScheme.primary.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on, color: colorScheme.primary, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _selectedSiteName,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_drop_down,
                  color: colorScheme.primary,
                  size: 20,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
