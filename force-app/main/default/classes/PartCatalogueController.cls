public with sharing class PartCatalogueController {

    public class PartPage {
        @AuraEnabled public List<Part__c> parts;
        @AuraEnabled public Integer total;
    }

    @AuraEnabled(cacheable=true)
    public static PartPage searchParts(String searchTerm, Integer pageSize, Integer pageNumber) {
        Integer size = (pageSize == null || pageSize < 1) ? 5 : Math.min(pageSize, 50);
        Integer pageNo = (pageNumber == null || pageNumber < 1) ? 1 : pageNumber;
        Integer rowOffset = (pageNo - 1) * size;
        if (rowOffset > 2000) {
            throw new AuraHandledException('Please narrow your search.'); // SOQL OFFSET limit
        }
        String term = '%' + (String.isBlank(searchTerm) ? '' : searchTerm.trim()) + '%';

        PartPage result = new PartPage();
        result.total = [
            SELECT COUNT() FROM Part__c
            WHERE Name LIKE :term OR SKU__c LIKE :term
            WITH USER_MODE
        ];
        result.parts = [
            SELECT Id, Name, SKU__c, Unit_Price__c, Stock__c
            FROM Part__c
            WHERE Name LIKE :term OR SKU__c LIKE :term
            WITH USER_MODE
            ORDER BY Name
            LIMIT :size OFFSET :rowOffset
        ];
        return result;
    }
}
