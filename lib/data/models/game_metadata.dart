class GameMetadata {
  const GameMetadata({this.event, this.site, this.termination, this.sourceUrl});

  final String? event;
  final String? site;
  final String? termination;
  final String? sourceUrl;

  Map<String, dynamic> toJson() => {
    'event': event,
    'site': site,
    'termination': termination,
    'sourceUrl': sourceUrl,
  };

  factory GameMetadata.fromJson(Map<String, dynamic> json) {
    return GameMetadata(
      event: json['event'] as String?,
      site: json['site'] as String?,
      termination: json['termination'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
    );
  }
}
