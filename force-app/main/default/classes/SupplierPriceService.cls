public with sharing class SupplierPriceService {

    // A typed shape for one supplier product; JSON.deserialize fills it in.
    public class SupplierItem {
        @AuraEnabled public Integer id;
        @AuraEnabled public String title;
        @AuraEnabled public Decimal price;
    }

    // The shape of the whole reply. Extra keys in the JSON (total, skip, limit) are ignored.
    private class SearchResponse {
        List<SupplierItem> products;
    }

    // Not cacheable on purpose: a live price must not come from the browser cache.
    @AuraEnabled
    public static List<SupplierItem> searchSupplier(String searchTerm) {
        if (String.isBlank(searchTerm)) {
            throw friendly('Enter a search term.');
        }

        HttpRequest req = new HttpRequest();
        // callout:Supplier_API is the Named Credential: no URL or secret lives in the code
        req.setEndpoint('callout:Supplier_API/products/search?limit=5&select=title,price&q='
            + EncodingUtil.urlEncode(searchTerm.trim(), 'UTF-8'));
        req.setMethod('GET');
        req.setTimeout(10000);

        HttpResponse res;
        try {
            res = new Http().send(req);
        } catch (CalloutException e) {
            throw friendly('The supplier service is not reachable. Please try again later.');
        }
        if (res.getStatusCode() != 200) {
            throw friendly('The supplier returned an error (' + res.getStatusCode() + ').');
        }

        SearchResponse parsed = (SearchResponse) JSON.deserialize(res.getBody(), SearchResponse.class);
        return parsed.products == null ? new List<SupplierItem>() : parsed.products;
    }

    private static AuraHandledException friendly(String message) {
        AuraHandledException ex = new AuraHandledException(message);
        ex.setMessage(message); // otherwise the user sees "Script-thrown exception"
        return ex;
    }
}