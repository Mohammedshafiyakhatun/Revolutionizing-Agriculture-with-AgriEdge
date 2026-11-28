@isTest
public class AgriEdgeOrderTests {

@isTest
public static void testOrderTaskCreator() {
    Profile platformProfile = [
        SELECT Id
        FROM Profile
        WHERE Name = 'Platform 1'
        LIMIT 1
    ];

    User testUser = new User(
        Username = 'tasktest' + DateTime.now().getTime() + '@example.com',
        FirstName = 'Test',
        LastName = 'Platform User',
        Email = 'tasktest@example.com',
        Alias = 'tstuser',
        ProfileId = platformProfile.Id,
        TimeZoneSidKey = 'America/New_York',
        LocaleSidKey = 'en_US',
        EmailEncodingKey = 'ISO-8859-1',
        LanguageLocaleKey = 'en_US'
    );
    insert testUser;

    System.runAs(testUser) {
        Account testAccount = new Account(Name = 'Test Customer');
        insert testAccount;

        AgriEdge_Order__c testOrder = new AgriEdge_Order__c(
            Payment_Status__c = 'Paid',
            Order_Status__c = 'Processing',
            Customer__c = testAccount.Id
        );
        insert testOrder;

        Test.startTest();
        OrderTaskCreator.createTaskForNewOrder(
            new List<Id>{ testOrder.Id }
        );
        Test.stopTest();

        List<Task> tasks = [
            SELECT Id, WhatId
            FROM Task
            WHERE WhatId = :testOrder.Id
        ];

        System.assert(!tasks.isEmpty(), 'At least one task should be created.');
    }
}


    @isTest
    public static void testOrderStatusUpdater() {
        AgriEdge_Order__c order1 = new AgriEdge_Order__c(
            Order_Status__c = 'New',
            Payment_Status__c = 'Pending'
        );
        insert order1;

        AgriEdge_Order__c order2 = new AgriEdge_Order__c(
            Order_Status__c = 'Processing',
            Payment_Status__c = 'Pending'
        );
        insert order2;

        AgriEdge_Order__c order3 = new AgriEdge_Order__c(
            Order_Status__c = 'Canceled',
            Payment_Status__c = 'Failed'
        );
        insert order3;

        Set<Id> orderIds = new Set<Id>{
            order1.Id,
            order2.Id,
            order3.Id
        };

        Test.startTest();
        OrderStatusUpdater.updateOrderStatus(orderIds);
        Test.stopTest();

        Map<Id, AgriEdge_Order__c> updatedOrders =
            new Map<Id, AgriEdge_Order__c>([
                SELECT Id, Order_Status__c
                FROM AgriEdge_Order__c
                WHERE Id IN :orderIds
            ]);

        System.assertEquals(
            'Processing',
            updatedOrders.get(order1.Id).Order_Status__c
        );
        System.assertEquals(
            'Processing',
            updatedOrders.get(order2.Id).Order_Status__c
        );
        System.assertEquals(
            'Canceled',
            updatedOrders.get(order3.Id).Order_Status__c
        );
    }

    @isTest
    public static void testOrderTotalUpdater() {
        AgriEdge_Order__c order1 = new AgriEdge_Order__c(
            Order_Status__c = 'New',
            Payment_Status__c = 'Pending'
        );
        insert order1;

        AgriEdge_Order__c order2 = new AgriEdge_Order__c(
            Order_Status__c = 'New',
            Payment_Status__c = 'Pending'
        );
        insert order2;

        AgriEdge_OrderItem__c item1 = new AgriEdge_OrderItem__c(
            Order__c = order1.Id,
            Quantity__c = 2,
            Unit_Price__c = 25
        );
        AgriEdge_OrderItem__c item2 = new AgriEdge_OrderItem__c(
            Order__c = order1.Id,
            Quantity__c = 1,
            Unit_Price__c = 30
        );
        insert new List<AgriEdge_OrderItem__c>{ item1, item2 };

        Set<Id> orderIds = new Set<Id>{ order1.Id, order2.Id };

        Test.startTest();
        OrderTotalUpdater.updateOrderTotal(orderIds);
        Test.stopTest();

        Map<Id, AgriEdge_Order__c> updatedOrders =
            new Map<Id, AgriEdge_Order__c>([
                SELECT Id, Total_Amount__c, Payment_Status__c
                FROM AgriEdge_Order__c
                WHERE Id IN :orderIds
            ]);

        System.assertEquals(
            Decimal.valueOf('80'),
            updatedOrders.get(order1.Id).Total_Amount__c
        );
        System.assertEquals(
            'Pending',
            updatedOrders.get(order1.Id).Payment_Status__c
        );
        System.assertEquals(
            Decimal.valueOf('0'),
            updatedOrders.get(order2.Id).Total_Amount__c
        );
        System.assertEquals(
            'Paid',
            updatedOrders.get(order2.Id).Payment_Status__c
        );
    }

    @isTest
public static void testSendOrderEmail() {
    Account testAccount = new Account(Name = 'Email Test Account');
    insert testAccount;

    insert new Contact(
        FirstName = 'Test',
        LastName = 'Customer',
        Email = 'test@example.com',
        AccountId = testAccount.Id
    );

    AgriEdge_Order__c testOrder = new AgriEdge_Order__c(
        Customer__c = testAccount.Id,
        Order_Status__c = 'Processing',
        Payment_Status__c = 'Pending',
        Shipping_Address__c = '123 Test Street',
        Total_Amount__c = 100
    );
    insert testOrder;

    Test.startTest();
    OrderEmailSender.sendOrderEmail(new Set<Id>{ testOrder.Id });
    Test.stopTest();

    System.assertEquals(
        1,
        Limits.getEmailInvocations(),
        'The sender should make one email-send call.'
    );
}
    @isTest
    public static void testAgriEdgeOrderShipmentHelper() {
        AgriEdge_Order__c testOrder = new AgriEdge_Order__c(
            Payment_Status__c = 'Paid',
            Order_Status__c = 'Processing'
        );
        insert testOrder;

        Test.startTest();
        AgriEdgeOrderShipmentHelper.processOrderStatusChange(
            new List<AgriEdge_Order__c>{ testOrder }
        );
        Test.stopTest();

        List<AgriEdge_Shipment__c> shipments = [
            SELECT Id, AgriEdge_Order__c, Status__c
            FROM AgriEdge_Shipment__c
            WHERE AgriEdge_Order__c = :testOrder.Id
        ];

        System.assertEquals(1, shipments.size());
        System.assertEquals('Pending', shipments[0].Status__c);
    }

    @isTest
    public static void testAgriEdgeOrderTrigger() {
        AgriEdge_Order__c testOrder = new AgriEdge_Order__c(
            Payment_Status__c = 'Pending',
            Order_Status__c = 'New'
        );
        insert testOrder;

        Test.startTest();
        testOrder.Payment_Status__c = 'Paid';
        update testOrder;
        Test.stopTest();

        AgriEdge_Order__c updatedOrder = [
            SELECT Order_Status__c
            FROM AgriEdge_Order__c
            WHERE Id = :testOrder.Id
        ];

        System.assertEquals('Delivered', updatedOrder.Order_Status__c);
    }

    @isTest
    public static void testAgriEdgeOrderTriggerHelper() {
        AgriEdgeOrderTriggerHelper.isTriggerExecuted = false;
        AgriEdgeOrderTriggerHelper.isTriggerExecuted = true;

        System.assertEquals(
            true,
            AgriEdgeOrderTriggerHelper.isTriggerExecuted
        );

        AgriEdgeOrderTriggerHelper.isTriggerExecuted = false;
    }
}