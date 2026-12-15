// Reads discount and approval limits from the Branch_Policy__mdt custom metadata.
// Nothing is hard-coded: an admin changes a record and the new limit applies at once.
public with sharing class BranchPolicyService {

    public class Policy {
        public String branchName;
        public Decimal maxDiscountPercent;
        public Decimal approvalLimit;
        public Boolean isDefault;
    }

    // Tests set this to avoid depending on the deployed records.
    @TestVisible private static List<Branch_Policy__mdt> testPolicies;

    private static List<Branch_Policy__mdt> allPolicies() {
        // getAll() reads the metadata cache: no SOQL query is used
        return testPolicies != null ? testPolicies : Branch_Policy__mdt.getAll().values();
    }

    public static Policy forBranch(String branchName) {
        Branch_Policy__mdt match;
        Branch_Policy__mdt fallback;
        for (Branch_Policy__mdt p : allPolicies()) {
            if (p.Branch_Name__c == 'Default') {
                fallback = p;
            } else if (String.isNotBlank(branchName) && p.Branch_Name__c == branchName) {
                match = p;
            }
        }
        Branch_Policy__mdt chosen = match != null ? match : fallback;
        if (chosen == null) {
            throw new IllegalArgumentException('No Branch Policy found, not even a Default record.');
        }
        Policy result = new Policy();
        result.branchName = chosen.Branch_Name__c;
        result.maxDiscountPercent = chosen.Max_Discount_Percent__c;
        result.approvalLimit = chosen.Approval_Limit__c;
        result.isDefault = match == null;
        return result;
    }

    public static Boolean discountAllowed(String branchName, Decimal percent) {
        return percent == null || percent <= forBranch(branchName).maxDiscountPercent;
    }

    public static Boolean needsApproval(String branchName, Decimal amount) {
        return amount != null && amount > forBranch(branchName).approvalLimit;
    }
}
