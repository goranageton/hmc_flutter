import 'dart:ui';

const double worldW = 960.0;
const double worldH = 540.0;
const double initialTimeSeconds = 600.0;
const double quickShiftTimeSeconds = 180.0;
const double orderBonusSeconds = 20.0;
const double urgentBonusSeconds = 15.0;
const double urgentItemTimeoutSeconds = 45.0;
const double coffeeBoostDurationSeconds = 15.0;
const double coffeeSipBoostSeconds = 8.0;
const double coffeeDrinkDurationSeconds = 0.8;
const double criticalEnergyThreshold = 25.0;
const double beltPauseLimitSeconds = 10.0;
const double beltPenaltySeconds = 10.0;
const double portalWrongPenaltySeconds = 5.0;
const double supportWrongPenaltySeconds = 20.0;
const double supportRingTimeoutSeconds = 15.0;
const int maxIncidentReports = 3;
const int beltCapacity = 5;

enum GamePhase { titleMenu, playing, paused, gameOver }

enum ShiftMode { quick3Min, full10Min }

enum DeviceType {
  evondos,
  dosell,
  bpMonitor,
  safetyAlarm,
  scale,
  camera,
}

enum DeviceStage {
  raw,
  cleaned,
  packed,
  portalPending,
  registered,
}

enum StationId { rekond, packing, computer }

enum FacingDir { down, up, left, right }

enum PlayerAnimState { idle, walk, clean, pack, computer }

enum BreakId { breakfast, lunch, afternoon }

enum SupportCallCaseId { bpPairing, brokenCharger, defectiveUnit }

enum TimeFlashKind { none, bonus, penalty, penalty5, penalty20, missed }

enum GameOverReason { time, incidents }

enum DeviceLocationKind { belt, carried, station, floor, shelf }

class ActiveBreakState {
  const ActiveBreakState({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.startLabel,
    required this.endLabel,
    required this.progress,
  });

  final BreakId id;
  final String title;
  final String subtitle;
  final String startLabel;
  final String endLabel;
  final double progress;
}

class WorkBreakDef {
  const WorkBreakDef({
    required this.id,
    required this.title,
    required this.bubbleText,
    required this.subtitle,
    required this.startMin,
    required this.endMin,
    required this.startLabel,
    required this.endLabel,
  });

  final BreakId id;
  final String title;
  final String bubbleText;
  final String subtitle;
  final double startMin;
  final double endMin;
  final String startLabel;
  final String endLabel;
}

const List<WorkBreakDef> workBreaks = [
  WorkBreakDef(
    id: BreakId.breakfast,
    title: 'FRUKOSTRAST',
    bubbleText: 'FRUKOST & KAFFE!',
    subtitle: '09:00 – 09:30 · Frukost med kaffe vid fikabordet',
    startMin: 9 * 60,
    endMin: 9 * 60 + 30,
    startLabel: '09:00',
    endLabel: '09:30',
  ),
  WorkBreakDef(
    id: BreakId.lunch,
    title: 'LUNCHRAST',
    bubbleText: 'LUNCHRAST!',
    subtitle: '12:00 – 12:45 · Lunch vid fikabordet',
    startMin: 12 * 60,
    endMin: 12 * 60 + 45,
    startLabel: '12:00',
    endLabel: '12:45',
  ),
  WorkBreakDef(
    id: BreakId.afternoon,
    title: 'EFTERMIDDAGSRAST',
    bubbleText: 'KAFFERAST!',
    subtitle: '15:00 – 15:30 · Kaffe & rast vid fikabordet',
    startMin: 15 * 60,
    endMin: 15 * 60 + 30,
    startLabel: '15:00',
    endLabel: '15:30',
  ),
];

class SupportCallOption {
  const SupportCallOption({
    required this.id,
    required this.text,
    required this.isCorrect,
  });

  final String id;
  final String text;
  final bool isCorrect;
}

class SupportCallDef {
  const SupportCallDef({
    required this.id,
    required this.title,
    required this.caller,
    required this.question,
    required this.options,
  });

  final SupportCallCaseId id;
  final String title;
  final String caller;
  final String question;
  final List<SupportCallOption> options;
}

class SupportCallState {
  const SupportCallState({
    required this.caseId,
    required this.callNumber,
    required this.totalCalls,
    required this.title,
    required this.caller,
    required this.question,
    required this.options,
  });

  final SupportCallCaseId caseId;
  final int callNumber;
  final int totalCalls;
  final String title;
  final String caller;
  final String question;
  final List<SupportCallOption> options;
}

const List<SupportCallDef> supportCallCases = [
  SupportCallDef(
    id: SupportCallCaseId.bpPairing,
    title: 'Parkoppling av blodtrycksmätare',
    caller: 'Hemtjänsten / Brukare',
    question:
        'Hej! Vi försöker koppla in en automatisk blodtrycksmätare hos en brukare, men får inte igång parkopplingen. Vad behöver vi göra?',
    options: [
      SupportCallOption(
        id: 'bp_correct',
        text:
            'Brukaren måste ha Vård och Hälsa-appen installerad i sin telefon för att kunna installera mätaren via appen.',
        isCorrect: true,
      ),
      SupportCallOption(
        id: 'bp_wrong_1',
        text:
            'Koppla blodtrycksmätaren direkt till en dator med USB-kabel och gör en fabriksåterställning.',
        isCorrect: false,
      ),
      SupportCallOption(
        id: 'bp_wrong_2',
        text:
            'Mätaren parkopplas helt automatiskt utan app så fort manschetten blåses upp tre gånger.',
        isCorrect: false,
      ),
    ],
  ),
  SupportCallDef(
    id: SupportCallCaseId.brokenCharger,
    title: 'Trasig laddkabel till trygghetslarm',
    caller: 'Boendepersonal',
    question:
        'Hej! Laddkabeln till en brukares trygghetslarm har gått sönder och larmet tar inte längre laddning. Hur löser vi det?',
    options: [
      SupportCallOption(
        id: 'charger_correct',
        text: 'Jag skickar en ny laddkabel till ert buffertförråd.',
        isCorrect: true,
      ),
      SupportCallOption(
        id: 'charger_wrong_1',
        text:
            'Använd valfri vanlig mobilladdare från närmaste butik istället så löser det sig.',
        isCorrect: false,
      ),
      SupportCallOption(
        id: 'charger_wrong_2',
        text:
            'Avregistrera brukaren direkt och släng hela trygghetslarmet i elektronikåtervinningen.',
        isCorrect: false,
      ),
    ],
  ),
  SupportCallDef(
    id: SupportCallCaseId.defectiveUnit,
    title: 'En enhet fungerar inte',
    caller: 'Kommunal sjuksköterska',
    question:
        'Hej! Vi har en enhet här ute som helt har slutat fungera trots omstart. Vad ska vi göra med den?',
    options: [
      SupportCallOption(
        id: 'unit_correct',
        text:
            'Skicka tillbaka den defekta enheten till oss och ta en ny från ert buffertförråd.',
        isCorrect: true,
      ),
      SupportCallOption(
        id: 'unit_wrong_1',
        text:
            'Skruva upp chassit på plats och prova att byta ut kretskortet själva.',
        isCorrect: false,
      ),
      SupportCallOption(
        id: 'unit_wrong_2',
        text:
            'Låt enheten ligga avstängd i en vecka och testa att starta den igen därefter.',
        isCorrect: false,
      ),
    ],
  ),
];

class DeviceDefinition {
  const DeviceDefinition({
    required this.type,
    required this.name,
    required this.shortName,
    required this.requiresPortalUnlink,
    required this.basePoints,
    required this.accentColor,
    required this.assetName,
  });

  final DeviceType type;
  final String name;
  final String shortName;
  final bool requiresPortalUnlink;
  final int basePoints;
  final Color accentColor;
  final String assetName;
}

const List<DeviceDefinition> deviceList = [
  DeviceDefinition(
    type: DeviceType.evondos,
    name: 'Evondos läkemedelsautomat',
    shortName: 'Evondos',
    requiresPortalUnlink: true,
    basePoints: 140,
    accentColor: Color(0xFF38BDF8),
    assetName: 'device_evondos.png',
  ),
  DeviceDefinition(
    type: DeviceType.dosell,
    name: 'Dosell läkemedelsautomat',
    shortName: 'Dosell',
    requiresPortalUnlink: true,
    basePoints: 140,
    accentColor: Color(0xFF34D399),
    assetName: 'device_dosell.png',
  ),
  DeviceDefinition(
    type: DeviceType.bpMonitor,
    name: 'Automatisk blodtrycksmätare',
    shortName: 'Blodtryck',
    requiresPortalUnlink: false,
    basePoints: 110,
    accentColor: Color(0xFF60A5FA),
    assetName: 'device_bp_monitor.png',
  ),
  DeviceDefinition(
    type: DeviceType.safetyAlarm,
    name: 'Trygghetslarm (klocka & halsband)',
    shortName: 'Trygghetslarm',
    requiresPortalUnlink: true,
    basePoints: 140,
    accentColor: Color(0xFFF87171),
    assetName: 'device_safety_alarm.png',
  ),
  DeviceDefinition(
    type: DeviceType.scale,
    name: 'Digital våg',
    shortName: 'Digital våg',
    requiresPortalUnlink: false,
    basePoints: 100,
    accentColor: Color(0xFF94A3B8),
    assetName: 'device_scale.png',
  ),
  DeviceDefinition(
    type: DeviceType.camera,
    name: 'Tillsynskamera',
    shortName: 'Kamera',
    requiresPortalUnlink: true,
    basePoints: 140,
    accentColor: Color(0xFFA78BFA),
    assetName: 'device_camera.png',
  ),
];

final Map<DeviceType, DeviceDefinition> deviceMap = {
  for (final d in deviceList) d.type: d,
};

const List<List<String>> portalNameGroups = [
  ['Oskar', 'Ossian', 'Olle', 'Omar', 'Orvar', 'Otto'],
  ['Tomte', 'Tomas', 'Tord', 'Torgny', 'Torkel', 'Torsten'],
  ['Karin', 'Klara', 'Kajsa', 'Kerstin', 'Katrin', 'Kalle'],
  ['Bengt', 'Börje', 'Bertil', 'Berit', 'Björn', 'Bodil'],
  ['Erik', 'Egon', 'Einar', 'Esbjörn', 'Emil', 'Edvin'],
  ['Astrid', 'Asta', 'Agneta', 'Alva', 'Anna', 'Alma'],
  ['Sven', 'Sixten', 'Sigvard', 'Stig', 'Stefan', 'Siv'],
  ['Maja', 'Majvor', 'Malin', 'Märta', 'Mats', 'Martin'],
  ['Gunnar', 'Göran', 'Gösta', 'Gunvor', 'Gullan', 'Gudrun'],
  ['Nils', 'Niklas', 'Nisse', 'Nora', 'Nelly', 'Nanna'],
  ['Ingrid', 'Ingeborg', 'Inga', 'Ingvar', 'Ivar', 'Ida'],
  ['Hjördis', 'Hjalmar', 'Hildegard', 'Henrik', 'Hans', 'Helga'],
  ['Lasse', 'Lina', 'Linnea', 'Lillemor', 'Lennart', 'Lars'],
  ['Ragnar', 'Rutger', 'Ronny', 'Rolf', 'Rut', 'Rosa'],
  ['Freja', 'Fritiof', 'Folke', 'Frida', 'Filip', 'Fredrik'],
  ['Dagny', 'David', 'Dan', 'Doris', 'Daniel', 'Disa'],
];

class PortalPromptState {
  const PortalPromptState({
    required this.itemId,
    required this.deviceType,
    required this.patientName,
    required this.options,
    required this.errorFlash,
    required this.wrongChoice,
  });

  final int itemId;
  final DeviceType deviceType;
  final String patientName;
  final List<String> options;
  final bool errorFlash;
  final String? wrongChoice;
}

class ShelfItemSummary {
  const ShelfItemSummary({
    required this.id,
    required this.type,
    required this.stage,
    required this.patientName,
  });

  final int id;
  final DeviceType type;
  final DeviceStage stage;
  final String? patientName;
}

class DeviceItem {
  DeviceItem({
    required this.id,
    required this.type,
    required this.stage,
    required this.progress,
    required this.patientName,
    required this.portalOptions,
    required this.locationKind,
    this.beltSlot,
    this.stationId,
    required this.x,
    required this.y,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.isUrgent = false,
    this.urgentTimeLeft = 0.0,
  });

  final int id;
  final DeviceType type;
  DeviceStage stage;
  double progress;
  String? patientName;
  List<String> portalOptions;
  DeviceLocationKind locationKind;
  int? beltSlot;
  StationId? stationId;
  double x;
  double y;
  double scaleX;
  double scaleY;
  bool isUrgent;
  double urgentTimeLeft;
}

class Station {
  Station({
    required this.id,
    required this.label,
    required this.rect,
    required this.itemSpots,
    required this.workZone,
    required this.itemIds,
  });

  final StationId id;
  final String label;
  final Rect rect;
  final List<Offset> itemSpots;
  final Rect workZone;
  final List<int?> itemIds;
}

class PlayerState {
  PlayerState({
    this.x = 472,
    this.y = 316,
    this.facing = FacingDir.down,
    this.animState = PlayerAnimState.idle,
    this.animTimer = 0,
    this.carriedItemId,
    this.scaleX = 1,
    this.scaleY = 1,
  });

  double x;
  double y;
  FacingDir facing;
  PlayerAnimState animState;
  double animTimer;
  int? carriedItemId;
  double scaleX;
  double scaleY;
}

class OrderQueue {
  OrderQueue({
    required this.items,
    this.completedIndex = 0,
    this.flashTimer = 0,
    this.resetFlashTimer = 0,
  });

  List<DeviceType> items;
  int completedIndex;
  double flashTimer;
  double resetFlashTimer;
}

class Particle {
  Particle({
    this.active = false,
    this.x = 0,
    this.y = 0,
    this.vx = 0,
    this.vy = 0,
    this.size = 4,
    this.color = const Color(0xFFFFFFFF),
    this.life = 0,
    this.maxLife = 1,
    this.gravity = 135,
  });

  bool active;
  double x;
  double y;
  double vx;
  double vy;
  double size;
  Color color;
  double life;
  double maxLife;
  double gravity;
}

class FloatingText {
  FloatingText({
    required this.x,
    required this.y,
    required this.vy,
    required this.text,
    required this.color,
    required this.life,
    required this.maxLife,
    this.big = false,
  });

  double x;
  double y;
  double vy;
  String text;
  Color color;
  double life;
  double maxLife;
  bool big;
}

class HighScoreEntry {
  const HighScoreEntry({
    required this.id,
    required this.name,
    required this.score,
    required this.completedItems,
    required this.completedOrders,
    required this.date,
  });

  final String id;
  final String name;
  final int score;
  final int completedItems;
  final int completedOrders;
  final String date;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'score': score,
        'completedItems': completedItems,
        'completedOrders': completedOrders,
        'date': date,
      };

  factory HighScoreEntry.fromJson(Map<String, dynamic> json) {
    return HighScoreEntry(
      id: (json['id'] as String?) ?? 'hs',
      name: (json['name'] as String?) ?? 'TEKNIKER',
      score: (json['score'] as num?)?.toInt() ?? 0,
      completedItems: (json['completedItems'] as num?)?.toInt() ?? 0,
      completedOrders: (json['completedOrders'] as num?)?.toInt() ?? 0,
      date: (json['date'] as String?) ?? '',
    );
  }
}

class HudSnapshot {
  const HudSnapshot({
    required this.phase,
    required this.timeRemaining,
    required this.timeExact,
    required this.score,
    required this.completedItems,
    required this.completedOrders,
    required this.beltPauseCount,
    required this.beltPaused,
    required this.beltEmergencyStopped,
    required this.beltPauseElapsed,
    required this.beltOccupancy,
    required this.beltCapacity,
    required this.orderItems,
    required this.orderCompletedIndex,
    required this.orderBonusFlash,
    required this.orderResetFlash,
    required this.timeFlash,
    required this.carriedDevice,
    required this.carriedStage,
    required this.activePrompt,
    required this.portalPrompt,
    required this.shelfOpen,
    required this.shelfItems,
    required this.shiftClockLabel,
    required this.activeBreak,
    required this.incidentReports,
    required this.maxIncidentReports,
    required this.gameOverReason,
    required this.phoneRinging,
    required this.phoneRingTimeLeft,
    required this.supportCall,
    required this.tempoLevel,
    required this.shiftMode,
    required this.comboStreak,
    required this.comboMultiplier,
    required this.coffeeBoostLeft,
    required this.coffeePotReady,
    required this.hasActiveUrgent,
    required this.energy,
    required this.isTired,
    required this.drinkingCoffee,
  });

  final GamePhase phase;
  final int timeRemaining;
  final double timeExact;
  final int score;
  final int completedItems;
  final int completedOrders;
  final int beltPauseCount;
  final bool beltPaused;
  final bool beltEmergencyStopped;
  final double beltPauseElapsed;
  final int beltOccupancy;
  final int beltCapacity;
  final List<DeviceType> orderItems;
  final int orderCompletedIndex;
  final bool orderBonusFlash;
  final bool orderResetFlash;
  final TimeFlashKind timeFlash;
  final DeviceType? carriedDevice;
  final DeviceStage? carriedStage;
  final String? activePrompt;
  final PortalPromptState? portalPrompt;
  final bool shelfOpen;
  final List<ShelfItemSummary> shelfItems;
  final String shiftClockLabel;
  final ActiveBreakState? activeBreak;
  final int incidentReports;
  final int maxIncidentReports;
  final GameOverReason? gameOverReason;
  final bool phoneRinging;
  final double phoneRingTimeLeft;
  final SupportCallState? supportCall;
  final int tempoLevel;
  final ShiftMode shiftMode;
  final int comboStreak;
  final double comboMultiplier;
  final double coffeeBoostLeft;
  final bool coffeePotReady;
  final bool hasActiveUrgent;
  final double energy; // 0..100
  final bool isTired; // energy < 25
  final bool drinkingCoffee;

  static HudSnapshot initial() => const HudSnapshot(
        phase: GamePhase.titleMenu,
        timeRemaining: 600,
        timeExact: initialTimeSeconds,
        score: 0,
        completedItems: 0,
        completedOrders: 0,
        beltPauseCount: 0,
        beltPaused: false,
        beltEmergencyStopped: false,
        beltPauseElapsed: 0,
        beltOccupancy: 0,
        beltCapacity: 5,
        orderItems: [DeviceType.evondos, DeviceType.bpMonitor, DeviceType.scale],
        orderCompletedIndex: 0,
        orderBonusFlash: false,
        orderResetFlash: false,
        timeFlash: TimeFlashKind.none,
        carriedDevice: null,
        carriedStage: null,
        activePrompt: null,
        portalPrompt: null,
        shelfOpen: false,
        shelfItems: [],
        shiftClockLabel: '07:00',
        activeBreak: null,
        incidentReports: 0,
        maxIncidentReports: 3,
        gameOverReason: null,
        phoneRinging: false,
        phoneRingTimeLeft: 0,
        supportCall: null,
        tempoLevel: 1,
        shiftMode: ShiftMode.full10Min,
        comboStreak: 0,
        comboMultiplier: 1.0,
        coffeeBoostLeft: 0.0,
        coffeePotReady: false,
        hasActiveUrgent: false,
        energy: 100.0,
        isTired: false,
        drinkingCoffee: false,
      );
}
