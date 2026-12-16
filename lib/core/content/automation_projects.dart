/// The Automation laboratory's project archive: the only data the Projects
/// drawer reads. Flutter work lives in `portfolio_content.dart` and never
/// appears here.
///
/// To file a project, add an [AutomationProject] to [automationProjects].
/// The drawer lists it, opens it and shows its images and links with no UI
/// change. Only real, finished or in-progress work: no placeholders,
/// invented clients or figures.
library;

/// Where a project stands. The drawer stamps each card with it.
enum AutomationProjectStatus {
  inProgress('In progress'),
  completed('Completed'),
  concept('Concept');

  const AutomationProjectStatus(this.label);
  final String label;
}

/// A picture of the project. [asset] must also be listed under `assets:`
/// in pubspec.yaml; [alt] is read to screen-reader users.
class AutomationProjectImage {
  const AutomationProjectImage(this.asset, {required this.alt});

  final String asset;
  final String alt;
}

/// A link out (repository, write-up, demo). Opened through `openLink`.
class AutomationProjectLink {
  const AutomationProjectLink(this.label, this.url);

  final String label;
  final String url;
}

class AutomationProject {
  const AutomationProject({
    required this.slug,
    required this.title,
    required this.summary,
    required this.description,
    required this.category,
    required this.status,
    this.technologies = const [],
    this.images = const [],
    this.links = const [],
  });

  /// Stable id, ready for a future `/automation/projects/:slug` route.
  final String slug;
  final String title;

  /// One line, on the closed index card.
  final String summary;

  /// Paragraphs (separated by a blank line), on the open card.
  final String description;

  /// Free text, e.g. 'Order intake'. No fixed taxonomy until there is work
  /// to sort.
  final String category;
  final AutomationProjectStatus status;
  final List<String> technologies;
  final List<AutomationProjectImage> images;
  final List<AutomationProjectLink> links;
}

/// Empty until there is real automation work to show.
const automationProjects = <AutomationProject>[];
