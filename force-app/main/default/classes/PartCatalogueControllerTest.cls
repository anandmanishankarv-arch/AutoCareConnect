@IsTest
private class PartCatalogueControllerTest {

    @TestSetup
    static void setup() {
        List<Part__c> parts = new List<Part__c>();
        for (Integer i = 1; i <= 5; i++) {
            parts.add(new Part__c(
                Name = 'Widget ' + i, SKU__c = 'WID-' + i,
                Unit_Price__c = 100, Stock__c = 10
            ));
        }
        insert parts;
    }

    @IsTest
    static void blankSearchReturnsFirstPageAndTotal() {
        PartCatalogueController.PartPage p = PartCatalogueController.searchParts('', 2, 1);
        System.assertEquals(5, p.total, 'All parts are counted');
        System.assertEquals(2, p.parts.size(), 'Page holds two rows');
    }

    @IsTest
    static void lastPageHoldsTheRemainder() {
        PartCatalogueController.PartPage p = PartCatalogueController.searchParts('', 2, 3);
        System.assertEquals(1, p.parts.size());
    }

    @IsTest
    static void searchMatchesNameAndSku() {
        System.assertEquals(1, PartCatalogueController.searchParts('Widget 3', 5, 1).total);
        System.assertEquals(1, PartCatalogueController.searchParts('WID-4', 5, 1).total);
        System.assertEquals(0, PartCatalogueController.searchParts('nothing', 5, 1).total);
    }

    @IsTest
    static void nullInputsFallBackToDefaults() {
        PartCatalogueController.PartPage p = PartCatalogueController.searchParts(null, null, null);
        System.assertEquals(5, p.parts.size(), 'Default page size is five');
    }

    @IsTest
    static void hugeOffsetIsRejected() {
        try {
            PartCatalogueController.searchParts('', 50, 100);
            System.assert(false, 'Should have thrown');
        } catch (AuraHandledException e) {
            System.assert(true);
        }
    }
}