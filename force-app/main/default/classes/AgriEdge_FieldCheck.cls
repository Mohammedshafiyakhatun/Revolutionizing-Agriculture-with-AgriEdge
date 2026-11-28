public class AgriEdge_FieldCheck {
    public static void checkFields() {
        Map<String, Schema.SObjectField> fieldMap =
            Schema.getGlobalDescribe()
                .get('AgriEdge_Order__c')
                .getDescribe()
                .fields.getMap();

        System.debug('CUSTOMER_FIELD=' + fieldMap.containsKey('customer__c'));
        System.debug('PAYMENT_STATUS_FIELD=' + fieldMap.containsKey('payment_status__c'));
        System.debug('ORDER_STATUS_FIELD=' + fieldMap.containsKey('order_status__c'));
    }
}