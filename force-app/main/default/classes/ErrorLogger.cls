// Small logger utility: one place that writes failures to Error_Log__c.
// Logging must never break the caller, so save() swallows its own errors.
public with sharing class ErrorLogger {

    // Builds a log record. Text is trimmed to fit the field sizes (100 / 18 / 2000).
    public static Error_Log__c build(String source, String recordId, String message) {
        return new Error_Log__c(
            Flow_Name__c = source == null ? null : source.abbreviate(100),
            Record_Id__c = recordId == null ? null : recordId.left(18),
            Error_Message__c = message == null ? null : message.abbreviate(2000)
        );
    }

    // Log one error straight away.
    public static void log(String source, String recordId, String message) {
        save(new List<Error_Log__c>{ build(source, recordId, message) });
    }

    // Log many errors with ONE insert (bulk safe).
    public static void save(List<Error_Log__c> entries) {
        if (entries == null || entries.isEmpty()) {
            return;
        }
        try {
            insert entries;
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'ErrorLogger could not save: ' + e.getMessage());
        }
    }
}