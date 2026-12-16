/// The process the Automation laboratory is about: one package delivery,
/// as a short chain of tasks. Pure Dart with no Flutter import, so the race
/// engine (a later phase) can read it unchanged.
///
/// The effort numbers are the model's own simulated time units, chosen to
/// be easy to follow, not measurements of any real business. The process
/// is generic, not a client project. Timing rules live in lab_sim.dart.
library;

/// What kind of obstacle a task is on the track.
enum TaskKind {
  /// The same work, done again for every order.
  repetitive,

  /// Something must be confirmed before the package can move on.
  checkpoint,

  /// Work passes from one person or tool to another.
  handoff,

  /// A judgement call. It stays with a person, automated or not.
  decision,
}

/// One task between the warehouse and the customer.
class LabTask {
  const LabTask({
    required this.id,
    required this.name,
    required this.label,
    required this.kind,
    required this.effort,
    required this.manualAction,
    required this.manual,
    required this.automated,
  });

  final String id;
  final String name;

  /// Short checkpoint label on the track.
  final String label;
  final TaskKind kind;

  /// Simulated time units the task takes when done by hand (or, for a
  /// decision, when the person decides).
  final int effort;

  /// What the car's status says while it is stopped here by hand.
  final String manualAction;

  /// How the manual car gets through it.
  final String manual;

  /// How the connected workflow gets through it.
  final String automated;

  /// Decisions stay with a person in both processes.
  bool get staysHuman => kind == TaskKind.decision;
}

/// A link in the workflow: what [from] produces is what [to] needs.
/// Only real hand-overs are listed, never "connect everything".
class LabConnection {
  const LabConnection({
    required this.from,
    required this.to,
    required this.carries,
  });

  final String from;
  final String to;

  /// What travels along the link, in plain words.
  final String carries;

  /// Stable key, used for the wires a visitor draws.
  String get id => '$from>$to';
}

class LabProcess {
  const LabProcess({
    required this.title,
    required this.origin,
    required this.destination,
    required this.tasks,
    required this.connections,
  });

  final String title;
  final String origin;
  final String destination;

  /// In track order, from [origin] to [destination].
  final List<LabTask> tasks;
  final List<LabConnection> connections;

  LabTask? taskById(String id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// The link that feeds [taskId], if it has one.
  LabConnection? inputOf(String taskId) {
    for (final c in connections) {
      if (c.to == taskId) return c;
    }
    return null;
  }
}

/// The experiment's order is a large one, so it always needs approval.
const deliveryProcess = LabProcess(
  title: 'Package delivery',
  origin: 'Warehouse',
  destination: 'Customer',
  tasks: [
    LabTask(
      id: 'order',
      name: 'Enter the order',
      label: 'Order entry',
      kind: TaskKind.repetitive,
      effort: 6,
      manualAction: 'Typing the order',
      manual: 'Someone copies each order from an email into a spreadsheet.',
      automated: 'The order is captured from the shop the moment it arrives.',
    ),
    LabTask(
      id: 'payment',
      name: 'Confirm payment',
      label: 'Payment check',
      kind: TaskKind.checkpoint,
      effort: 5,
      manualAction: 'Checking the bank',
      manual: 'Someone opens the bank account and looks for the transfer.',
      automated:
          'The payment provider confirms it. If confirmation never comes, '
          'the run pauses and asks a person.',
    ),
    LabTask(
      id: 'approval',
      name: 'Approve large orders',
      label: 'Approval',
      kind: TaskKind.decision,
      effort: 4,
      manualAction: 'Manager approving',
      manual: 'A manager checks large orders before they leave.',
      automated:
          'Large orders still wait for the manager. The workflow brings '
          'them the order and the payment, so the decision is quick.',
    ),
    LabTask(
      id: 'courier',
      name: 'Book the courier',
      label: 'Courier booking',
      kind: TaskKind.handoff,
      effort: 6,
      manualAction: 'Booking the courier',
      manual: 'Someone fills in the courier form and waits for a reply.',
      automated: 'The courier is booked through its API with the address.',
    ),
    LabTask(
      id: 'notify',
      name: 'Tell the customer',
      label: 'Customer email',
      kind: TaskKind.repetitive,
      effort: 3,
      manualAction: 'Writing the email',
      manual: 'Someone writes the same shipping email again.',
      automated: 'The customer gets the tracking link as soon as it exists.',
    ),
  ],
  connections: [
    LabConnection(from: 'order', to: 'payment', carries: 'order details'),
    LabConnection(from: 'payment', to: 'approval', carries: 'paid order'),
    LabConnection(from: 'approval', to: 'courier', carries: 'approved order'),
    LabConnection(from: 'courier', to: 'notify', carries: 'tracking number'),
  ],
);
