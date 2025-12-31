// models/fixture_model.dart

class FixtureModel {
  final String id;
  final String fixtureId;
  final String leagueId;
  final String leagueName;
  final String? leagueLogo;
  final String homeTeamId;
  final String homeTeamName;
  final String? homeTeamLogo;
  final String awayTeamId;
  final String awayTeamName;
  final String? awayTeamLogo;
  final int? homeScore;
  final int? awayScore;
  final String status;
  final DateTime fixtureDate;
  final String? venue;
  final String? referee;
  final int commentsCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final LeagueModel? league; // Add this

  FixtureModel({
    required this.id,
    required this.fixtureId,
    required this.leagueId,
    required this.leagueName,
    this.leagueLogo,
    required this.homeTeamId,
    required this.homeTeamName,
    this.homeTeamLogo,
    required this.awayTeamId,
    required this.awayTeamName,
    this.awayTeamLogo,
    this.homeScore,
    this.awayScore,
    required this.status,
    required this.fixtureDate,
    this.venue,
    this.referee,
    this.commentsCount = 0,
    required this.createdAt,
    required this.updatedAt,
    this.league, // Add this
  });

  factory FixtureModel.fromJson(Map<String, dynamic> json) {
    return FixtureModel(
      id: json['id'].toString(),
      fixtureId: json['fixture_id'].toString(),
      leagueId: json['league_id'].toString(),
      leagueName: json['league_name'] ?? '',
      leagueLogo: json['league_logo']?.toString(),
      homeTeamId: json['home_team_id'].toString(),
      homeTeamName: json['home_team_name'] ?? '',
      homeTeamLogo: json['home_team_logo']?.toString(),
      awayTeamId: json['away_team_id'].toString(),
      awayTeamName: json['away_team_name'] ?? '',
      awayTeamLogo: json['away_team_logo']?.toString(),
      homeScore: json['home_score'] != null ? int.tryParse(json['home_score'].toString()) : null,
      awayScore: json['away_score'] != null ? int.tryParse(json['away_score'].toString()) : null,
      status: json['status'] ?? 'NS',
      fixtureDate: DateTime.tryParse(json['fixture_date'] ?? '') ?? DateTime.now(),
      venue: json['venue']?.toString(),
      referee: json['referee']?.toString(),
      commentsCount: _safeParseInt(json['comments_count']),
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at'] ?? '') ?? DateTime.now(),
      league: json['league'] != null ? LeagueModel.fromJson(json['league']) : null, // Add this
    );
  }

  static int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.round();
    return 0;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fixture_id': fixtureId,
      'league_id': leagueId,
      'league_name': leagueName,
      'league_logo': leagueLogo,
      'home_team_id': homeTeamId,
      'home_team_name': homeTeamName,
      'home_team_logo': homeTeamLogo,
      'away_team_id': awayTeamId,
      'away_team_name': awayTeamName,
      'away_team_logo': awayTeamLogo,
      'home_score': homeScore,
      'away_score': awayScore,
      'status': status,
      'fixture_date': fixtureDate.toIso8601String(),
      'venue': venue,
      'referee': referee,
      'comments_count': commentsCount,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'league': league?.toJson(),
    };
  }

  bool get isLive => status == 'LIVE' || status == '1H' || status == '2H' || status == 'HT';
  bool get isFinished => status == 'FT' || status == 'AET' || status == 'PEN';
  bool get isUpcoming => status == 'NS' || status == 'TBD';
  bool get hasScore => homeScore != null && awayScore != null;

  String get statusDisplay {
    switch (status) {
      case 'NS':
        return 'Not Started';
      case 'LIVE':
      case '1H':
        return 'First Half';
      case 'HT':
        return 'Half Time';
      case '2H':
        return 'Second Half';
      case 'FT':
        return 'Full Time';
      case 'AET':
        return 'Extra Time';
      case 'PEN':
        return 'Penalties';
      case 'PST':
        return 'Postponed';
      case 'CANC':
        return 'Cancelled';
      case 'ABD':
        return 'Abandoned';
      default:
        return status;
    }
  }

  FixtureModel copyWith({
    String? id,
    String? fixtureId,
    String? leagueId,
    String? leagueName,
    String? leagueLogo,
    String? homeTeamId,
    String? homeTeamName,
    String? homeTeamLogo,
    String? awayTeamId,
    String? awayTeamName,
    String? awayTeamLogo,
    int? homeScore,
    int? awayScore,
    String? status,
    DateTime? fixtureDate,
    String? venue,
    String? referee,
    int? commentsCount,
    DateTime? createdAt,
    DateTime? updatedAt,
    LeagueModel? league,
  }) {
    return FixtureModel(
      id: id ?? this.id,
      fixtureId: fixtureId ?? this.fixtureId,
      leagueId: leagueId ?? this.leagueId,
      leagueName: leagueName ?? this.leagueName,
      leagueLogo: leagueLogo ?? this.leagueLogo,
      homeTeamId: homeTeamId ?? this.homeTeamId,
      homeTeamName: homeTeamName ?? this.homeTeamName,
      homeTeamLogo: homeTeamLogo ?? this.homeTeamLogo,
      awayTeamId: awayTeamId ?? this.awayTeamId,
      awayTeamName: awayTeamName ?? this.awayTeamName,
      awayTeamLogo: awayTeamLogo ?? this.awayTeamLogo,
      homeScore: homeScore ?? this.homeScore,
      awayScore: awayScore ?? this.awayScore,
      status: status ?? this.status,
      fixtureDate: fixtureDate ?? this.fixtureDate,
      venue: venue ?? this.venue,
      referee: referee ?? this.referee,
      commentsCount: commentsCount ?? this.commentsCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      league: league ?? this.league,
    );
  }
}

class LeagueModel {
  final String id;
  final String leagueId;
  final String name;
  final String country;
  final String? logo;
  final String? flag;
  final int season;
  final bool isActive;

  LeagueModel({
    required this.id,
    required this.leagueId,
    required this.name,
    required this.country,
    this.logo,
    this.flag,
    required this.season,
    this.isActive = true,
  });

  factory LeagueModel.fromJson(Map<String, dynamic> json) {
    return LeagueModel(
      id: json['id'].toString(),
      leagueId: json['league_id'].toString(),
      name: json['name'] ?? '',
      country: json['country'] ?? '',
      logo: json['logo']?.toString(),
      flag: json['flag']?.toString(),
      season: int.tryParse(json['season'].toString()) ?? DateTime.now().year,
      isActive: json['is_active'] == true || json['is_active'] == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'league_id': leagueId,
      'name': name,
      'country': country,
      'logo': logo,
      'flag': flag,
      'season': season,
      'is_active': isActive,
    };
  }
}

class StandingModel {
  final int rank;
  final String teamId;
  final String teamName;
  final String? teamLogo;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int goalDifference;
  final int points;
  final String? form;

  StandingModel({
    required this.rank,
    required this.teamId,
    required this.teamName,
    this.teamLogo,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.goalDifference,
    required this.points,
    this.form,
  });

  factory StandingModel.fromJson(Map<String, dynamic> json) {
    return StandingModel(
      rank: int.tryParse(json['rank'].toString()) ?? 0,
      teamId: json['team_id'].toString(),
      teamName: json['team_name'] ?? '',
      teamLogo: json['team_logo']?.toString(),
      played: int.tryParse(json['played'].toString()) ?? 0,
      won: int.tryParse(json['won'].toString()) ?? 0,
      drawn: int.tryParse(json['drawn'].toString()) ?? 0,
      lost: int.tryParse(json['lost'].toString()) ?? 0,
      goalsFor: int.tryParse(json['goals_for'].toString()) ?? 0,
      goalsAgainst: int.tryParse(json['goals_against'].toString()) ?? 0,
      goalDifference: int.tryParse(json['goal_difference'].toString()) ?? 0,
      points: int.tryParse(json['points'].toString()) ?? 0,
      form: json['form']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rank': rank,
      'team_id': teamId,
      'team_name': teamName,
      'team_logo': teamLogo,
      'played': played,
      'won': won,
      'drawn': drawn,
      'lost': lost,
      'goals_for': goalsFor,
      'goals_against': goalsAgainst,
      'goal_difference': goalDifference,
      'points': points,
      'form': form,
    };
  }
}