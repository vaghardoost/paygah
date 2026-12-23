/// The kinds of things in a schema that have columns and rows.
enum RelationKind {
  table('Table', 'Tables'),
  partitionedTable('Partitioned table', 'Partitioned tables'),
  foreignTable('Foreign table', 'Foreign tables'),
  view('View', 'Views'),
  materializedView('Materialized view', 'Materialized views');

  const RelationKind(this.label, this.pluralLabel);

  final String label;
  final String pluralLabel;
}

/// A table or view.
class Relation {
  const Relation({
    required this.schema,
    required this.name,
    required this.kind,
  });

  final String schema;
  final String name;
  final RelationKind kind;

  @override
  bool operator ==(Object other) =>
      other is Relation &&
      other.schema == schema &&
      other.name == name &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(schema, name, kind);
}

class RelationColumn {
  const RelationColumn({
    required this.name,
    required this.type,
    this.isPrimaryKey = false,
    this.reference,
  });

  final String name;

  /// The name that the database uses for the type.
  final String type;

  /// Whether the column is the primary key, or a part of it.
  final bool isPrimaryKey;

  /// What the column refers to, if it is a foreign key of its own. Null if it
  /// is only a part of one, because its value does not identify a row then.
  final ColumnReference? reference;
}

/// The other end of a foreign key.
class ColumnReference {
  const ColumnReference({required this.relation, required this.column});

  final Relation relation;
  final String column;
}
