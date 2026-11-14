package com.aptech.boutquetShop;

import com.aptech.boutquetShop.dto.CheckoutDTO;
import com.aptech.boutquetShop.dto.UserAccountDTO;
import com.aptech.boutquetShop.entities.*;
import com.aptech.boutquetShop.repositories.*;
import com.aptech.boutquetShop.service.impl.AuthService;
import com.aptech.boutquetShop.service.impl.CheckoutService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.boot.test.mock.mockito.SpyBean;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@DataJpaTest(properties = {
    "spring.jpa.database-platform=org.hibernate.dialect.H2Dialect", "spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.H2Dialect",
    "spring.jpa.hibernate.ddl-auto=create-drop", "spring.jpa.show-sql=false",
    "payment.card.simulation-enabled=true"
})
@Import(CheckoutService.class)
@Transactional(propagation = Propagation.NOT_SUPPORTED)
class CheckoutServiceTests {
    @Autowired CheckoutService checkout;
    @MockBean AuthService authService;
    @Autowired CartRepository carts;
    @Autowired CartItemsRepository cartItems;
    @Autowired BouquetRepository bouquets;
    @Autowired OrderRepository orders;
    @Autowired OrderItemsRepository orderItems;
    @SpyBean RecipientsRepository recipients;
    private Integer bouquetId;
    private Integer cartId;

    @BeforeEach
    void setup() {
        recipients.deleteAll();
        orderItems.deleteAll();
        orders.deleteAll();
        cartItems.deleteAll();
        carts.deleteAll();
        bouquets.deleteAll();
        UserAccountDTO.UserInforResponseDTO user = new UserAccountDTO.UserInforResponseDTO();
        user.setId(10);
        when(authService.getUserInforFromJWT()).thenReturn(user);
        ReflectionTestUtils.setField(checkout, "simulationEnabled", true);
        Bouquets bouquet = new Bouquets();
        bouquet.setName("Test bouquet");
        bouquet.setPrice(690000.0);
        bouquet.setActive(true);
        bouquetId = bouquets.saveAndFlush(bouquet).getId();
        Carts cart = new Carts();
        cart.setUserId(10);
        cartId = carts.saveAndFlush(cart).getId();
        CartItems line = new CartItems();
        line.setCartId(cartId);
        line.setBouquetId(bouquetId);
        line.setQuantity(2);
        line.setUnitPrice(1.0); // Checkout must use the database product price.
        cartItems.saveAndFlush(line);
    }

    CheckoutDTO.Request request(String method, String result) {
        CheckoutDTO.Request req = new CheckoutDTO.Request();
        req.setPaymentMethod(method);
        req.setSimulationResult(result);
        CheckoutDTO.Recipient recipient = new CheckoutDTO.Recipient();
        recipient.setName(" Test Customer ");
        recipient.setAddress("123 Flower Street, Hanoi");
        recipient.setPhone("0901234567");
        recipient.setMessage("Happy birthday");
        req.setRecipient(recipient);
        return req;
    }

    @Test
    void cashOrderPersistsRecipientAndLinesAndClearsOnlyCurrentCart() {
        Carts another = new Carts();
        another.setUserId(20);
        another = carts.saveAndFlush(another);
        CartItems otherLine = new CartItems();
        otherLine.setCartId(another.getId());
        otherLine.setBouquetId(bouquetId);
        otherLine.setQuantity(1);
        otherLine.setUnitPrice(690000.0);
        cartItems.saveAndFlush(otherLine);

        CheckoutDTO.Receipt receipt = checkout.checkout(request("By Cash", null));
        assertEquals(1380000.0, receipt.getTotalAmount());
        assertEquals("N", receipt.getPaymentStatus());
        assertEquals("OB", receipt.getStatus());
        assertFalse(receipt.isSimulatedPayment());
        Orders order = orders.findById(receipt.getOrderId()).get();
        assertEquals(10, order.getUserId().intValue());
        assertEquals("By Cash", order.getPaymentMethod());
        assertNotNull(order.getCreatedAt());
        assertNotNull(order.getDeliveryDate());
        assertEquals("Test Customer", recipients.findByOrderId(order.getId()).get().getName());
        assertEquals(1, orderItems.count());
        assertEquals(690000.0, orderItems.findAll().get(0).getUnitPrice());
        assertTrue(cartItems.findByCartId(cartId).isEmpty());
        assertEquals(1, cartItems.findByCartId(another.getId()).size());
    }

    @Test
    void approvedSimulatedCardIsPaidAndConsumesCart() {
        CheckoutDTO.Receipt receipt = checkout.checkout(request("Credit Card", "APPROVED"));
        assertEquals("Y", receipt.getPaymentStatus());
        assertEquals("Credit Card", receipt.getPaymentMethod());
        assertTrue(receipt.isSimulatedPayment());
        assertTrue(cartItems.findByCartId(cartId).isEmpty());
    }

    @Test
    void declinedCardDoesNotCreateOrderOrConsumeCart() {
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(request("Credit Card", "DECLINED")));
        assertEquals(0, orders.count());
        assertEquals(1, cartItems.count());
    }

    @Test
    void invalidOrMissingPaymentChoiceIsRejected() {
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(request("Other", null)));
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(request("Credit Card", null)));
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(request("Credit Card", "anything")));
        assertEquals(0, orders.count());
        assertEquals(1, cartItems.count());
    }

    @Test
    void invalidDeliveryInformationIsRejectedBeforeSaving() {
        CheckoutDTO.Request req = request("By Cash", null);
        req.getRecipient().setPhone("abc");
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(req));
        req.setRecipient(null);
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(req));
        assertEquals(0, orders.count());
    }

    @Test
    void inactiveProductCannotBeOrdered() {
        Bouquets bouquet = bouquets.findById(bouquetId).get();
        bouquet.setActive(false);
        bouquets.saveAndFlush(bouquet);
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(request("By Cash", null)));
        assertEquals(0, orders.count());
        assertEquals(1, cartItems.count());
    }

    @Test
    void repeatedSubmissionCannotCreateAnotherOrderFromEmptyCart() {
        checkout.checkout(request("By Cash", null));
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(request("By Cash", null)));
        assertEquals(1, orders.count());
    }

    @Test
    @org.springframework.test.annotation.DirtiesContext
    void persistenceFailureRollsBackWholeOrderAndKeepsCart() {
        doThrow(new DataIntegrityViolationException("Simulated database failure"))
            .when(recipients).saveAndFlush(any(Recipients.class));
        assertThrows(DataIntegrityViolationException.class, () -> checkout.checkout(request("By Cash", null)));
        assertEquals(0, orders.count());
        assertEquals(0, orderItems.count());
        assertEquals(1, cartItems.count());
    }

    @Test
    void disablingCardSimulationStillAllowsCash() {
        ReflectionTestUtils.setField(checkout, "simulationEnabled", false);
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(request("Credit Card", "APPROVED")));
        assertEquals("N", checkout.checkout(request("By Cash", null)).getPaymentStatus());
    }
    @Test
    void recipientTextLimitsMatchDatabaseColumns() {
        CheckoutDTO.Request req = request("By Cash", null);
        String tooLong = new String(new char[256]).replace('\0', 'a');
        req.getRecipient().setAddress(tooLong);
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(req));
        req.getRecipient().setAddress(tooLong.substring(0, 255));
        req.getRecipient().setMessage(tooLong);
        assertThrows(IllegalArgumentException.class, () -> checkout.checkout(req));
        assertEquals(0, orders.count());
        req.getRecipient().setMessage(tooLong.substring(0, 255));
        CheckoutDTO.Receipt receipt = checkout.checkout(req);
        assertEquals(255, recipients.findByOrderId(receipt.getOrderId()).get().getMessage().length());
    }
}
