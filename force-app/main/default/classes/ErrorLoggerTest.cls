@IsTest
private class ErrorLoggerTest {

    @IsTest
    static void logSavesOneRecord() {
        ErrorLogger.log('MyFlow', '001000000000001AAA', 'Something broke');
        Error_Log__c saved = [SELECT Flow_Name__c, Record_Id__c, Error_Message__c FROM Error_Log__c];
        System.assertEquals('MyFlow', saved.Flow_Name__c);
        System.assertEquals('001000000000001AAA', saved.Record_Id__c);
        System.assertEquals('Something broke', saved.Error_Message__c);
    }

    @IsTest
    static void veryLongTextIsTrimmedToFit() {
        ErrorLogger.log('S'.repeat(300), 'R'.repeat(40), 'M'.repeat(5000));
        Error_Log__c saved = [SELECT Flow_Name__c, Record_Id__c, Error_Message__c FROM Error_Log__c];
        System.assertEquals(100, saved.Flow_Name__c.length());
        System.assertEquals(18, saved.Record_Id__c.length());
        System.assertEquals(2000, saved.Error_Message__c.length());
    }

    @IsTest
    static void saveManyUsesOneInsert() {
        List<Error_Log__c> entries = new List<Error_Log__c>{
            ErrorLogger.build('A', null, 'one'),
            ErrorLogger.build('B', null, 'two')
        };
        ErrorLogger.save(entries);
        System.assertEquals(2, [SELECT COUNT() FROM Error_Log__c]);
        System.assertEquals(1, Limits.getDmlStatements());
    }

    @IsTest
    static void emptyOrNullListDoesNothing() {
        ErrorLogger.save(null);
        ErrorLogger.save(new List<Error_Log__c>());
        System.assertEquals(0, [SELECT COUNT() FROM Error_Log__c]);
    }
}