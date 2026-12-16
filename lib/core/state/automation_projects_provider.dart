import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:portfolio/core/content/automation_projects.dart';

/// The Automation project archive. Tests override it with fixtures.
final automationProjectsProvider = Provider<List<AutomationProject>>(
  (_) => automationProjects,
);
