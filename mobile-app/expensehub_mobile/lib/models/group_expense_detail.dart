import '../utils/json_utils.dart';

class GroupExpenseSplit {
  final String id;
  final String userId;
  final String? userName;
  final double shareAmount;

  GroupExpenseSplit({
    required this.id,
    required this.userId,
    required this.shareAmount,
    this.userName,
  });

  factory GroupExpenseSplit.fromJson(Map<String, dynamic> json) {
    return GroupExpenseSplit(
      id: JsonUtils.parseId(json['id']),
      userId: JsonUtils.parseId(json['userId']),
      userName: JsonUtils.parseOptionalString(json['userName']),
      shareAmount: JsonUtils.parseDouble(json['shareAmount']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'shareAmount': shareAmount,
    };
  }
}

class GroupExpenseDetail {
  final String id;
  final String description;
  final double amount;
  final String expenseDate;
  final String paidById;
  final String paidByName;
  final String? categoryId;
  final String? categoryName;
  final List<GroupExpenseSplit> splits;

  final String? updatedByName;
  final DateTime? updatedAt;
  final int version;

  GroupExpenseDetail({
    required this.id,
    required this.description,
    required this.amount,
    required this.expenseDate,
    required this.paidById,
    required this.paidByName,
    required this.splits,
    this.categoryId,
    this.categoryName,
    this.updatedByName,
    this.updatedAt,
    this.version = 1,
  });

  factory GroupExpenseDetail.fromJson(Map<String, dynamic> json) {
    return GroupExpenseDetail(
      id: JsonUtils.parseId(json['id']),
      description: JsonUtils.parseString(json['description']),
      amount: JsonUtils.parseDouble(json['amount']),
      expenseDate: JsonUtils.parseString(json['expenseDate']),
      paidById: JsonUtils.parseId(json['paidById']),
      paidByName: JsonUtils.parseString(json['paidByName']),
      categoryId: JsonUtils.parseOptionalId(json['categoryId']),
      categoryName: JsonUtils.parseOptionalString(json['categoryName']),
      splits: (json['splits'] as List? ?? [])
          .map(
            (item) => GroupExpenseSplit.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(),
      updatedByName: JsonUtils.parseOptionalString(json['updatedByName']),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : null,
      version: json['version'] ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'description': description,
      'amount': amount,
      'expenseDate': expenseDate,
      'paidById': paidById,
      'paidByName': paidByName,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'splits': splits.map((split) => split.toJson()).toList(),
      'updatedByName': updatedByName,
      'updatedAt': updatedAt?.toIso8601String(),
      'version': version,
    };
  }
}