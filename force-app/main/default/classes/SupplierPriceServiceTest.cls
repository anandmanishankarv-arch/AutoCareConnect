@IsTest
private class SupplierPriceServiceTest {

    private class FakeSupplier implements HttpCalloutMock {
        Integer statusCode;
        String body;
        FakeSupplier(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(body);
            return res;
        }
    }

    private class UnreachableSupplier implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            throw new CalloutException('Unreachable');
        }
    }

    @IsTest
    static void parsesProductsFromJson() {
        Test.setMock(HttpCalloutMock.class, new FakeSupplier(200,
            '{"products":[{"id":1,"title":"Engine Oil","price":12.5},'
            + '{"id":2,"title":"Oil Filter","price":4}],"total":2,"skip":0,"limit":5}'));
        List<SupplierPriceService.SupplierItem> items = SupplierPriceService.searchSupplier('oil');
        System.assertEquals(2, items.size());
        System.assertEquals('Engine Oil', items[0].title);
        System.assertEquals(12.5, items[0].price);
    }

    @IsTest
    static void noMatchGivesEmptyList() {
        Test.setMock(HttpCalloutMock.class, new FakeSupplier(200, '{"products":[],"total":0}'));
        System.assertEquals(0, SupplierPriceService.searchSupplier('zzz').size());
    }

    @IsTest
    static void blankTermIsRejected() {
        try {
            SupplierPriceService.searchSupplier('  ');
            System.assert(false, 'Should have thrown');
        } catch (AuraHandledException e) {
            System.assertEquals('Enter a search term.', e.getMessage());
        }
    }

    @IsTest
    static void errorStatusGivesFriendlyMessage() {
        Test.setMock(HttpCalloutMock.class, new FakeSupplier(500, 'oops'));
        try {
            SupplierPriceService.searchSupplier('oil');
            System.assert(false, 'Should have thrown');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('500'), 'Message names the status');
        }
    }

    @IsTest
    static void unreachableSupplierGivesFriendlyMessage() {
        Test.setMock(HttpCalloutMock.class, new UnreachableSupplier());
        try {
            SupplierPriceService.searchSupplier('oil');
            System.assert(false, 'Should have thrown');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('not reachable'));
        }
    }
}