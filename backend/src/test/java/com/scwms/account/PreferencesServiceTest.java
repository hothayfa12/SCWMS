
package com.scwms.account;

import com.scwms.common.ApiException;
import com.scwms.security.Actor;
import org.bson.Document;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class PreferencesServiceTest {

    private MongoTemplate mongo;
    private Actor actor;
    private PreferencesService service;

    @BeforeEach
    void setUp() {
        mongo = mock(MongoTemplate.class);
        actor = mock(Actor.class);

        when(actor.id()).thenReturn(1L);

        service = new PreferencesServiceImpl(mongo, actor);
    }

    @Test
    void returnsDefaultPreferencesForNewUser() {
        var result = service.get();

        assertEquals("LIGHT", result.get("theme"));
        assertEquals(20, result.get("pageSize"));
        assertEquals(false, result.get("emailNotifications"));
    }

    @Test
    void readsEnabledEmailNotifications() {
        mockPreferences(true);

        var result = service.get();

        assertEquals(true, result.get("emailNotifications"));
    }

    @Test
    void readsDisabledEmailNotifications() {
        mockPreferences(false);

        var result = service.get();

        assertEquals(false, result.get("emailNotifications"));
    }

    @Test
    void enablesAllEmailNotificationTypes() {
        mockPreferences(true);

        var result = service.put(
                new PreferencesService.Write("DARK", 50, true)
        );

        Document fields = captureUpdate().get("$set", Document.class);
        Document flags = fields.get("emailNotifications", Document.class);

        assertEquals("DARK", fields.get("theme"));
        assertEquals(50, fields.get("pageSize"));

        assertEquals(true, flags.get("purchaseApprovals"));
        assertEquals(true, flags.get("lowStock"));
        assertEquals(true, flags.get("deliveryDelays"));

        assertEquals(true, result.get("emailNotifications"));
    }

    @Test
    void disablesAllEmailNotificationTypes() {
        mockPreferences(false);

        service.put(
                new PreferencesService.Write("LIGHT", 20, false)
        );

        Document fields = captureUpdate().get("$set", Document.class);
        Document flags = fields.get("emailNotifications", Document.class);

        assertEquals(false, flags.get("purchaseApprovals"));
        assertEquals(false, flags.get("lowStock"));
        assertEquals(false, flags.get("deliveryDelays"));
    }

    @Test
    void preservesExistingNotificationsWhenValueIsOmitted() {
        mockPreferences(true);

        service.put(
                new PreferencesService.Write("SYSTEM", 100, null)
        );

        Document update = captureUpdate();
        Document fields = update.get("$set", Document.class);

        assertFalse(fields.containsKey("emailNotifications"));

        Document defaults = update.get("$setOnInsert", Document.class);
        Document flags = defaults.get("emailNotifications", Document.class);

        assertEquals(false, flags.get("purchaseApprovals"));
        assertEquals(false, flags.get("lowStock"));
        assertEquals(false, flags.get("deliveryDelays"));
    }

    @Test
    void rejectsInvalidTheme() {
        assertThrows(ApiException.class, () ->
                service.put(
                        new PreferencesService.Write("INVALID", 20, true)
                )
        );

        verifyNoInteractions(mongo);
    }

    @Test
    void rejectsInvalidPageSize() {
        assertThrows(ApiException.class, () ->
                service.put(
                        new PreferencesService.Write("LIGHT", 999, true)
                )
        );

        verifyNoInteractions(mongo);
    }

    @Test
    void supportsLegacyBooleanPreferences() {
        when(mongo.findOne(
                any(Query.class),
                eq(Document.class),
                eq("user_preferences")
        )).thenReturn(
                new Document("theme", "LIGHT")
                        .append("pageSize", 20)
                        .append("emailNotifications", true)
        );

        assertEquals(true, service.get().get("emailNotifications"));
    }

    @Test
    void readsPartiallyEnabledNotificationSettings() {
        when(mongo.findOne(
                any(Query.class),
                eq(Document.class),
                eq("user_preferences")
        )).thenReturn(
                new Document("theme", "LIGHT")
                        .append("pageSize", 20)
                        .append("emailNotifications",
                                new Document("purchaseApprovals", false)
                                        .append("lowStock", true)
                                        .append("deliveryDelays", false))
        );

        assertEquals(true, service.get().get("emailNotifications"));
    }

    private void mockPreferences(boolean enabled) {
        when(mongo.findOne(
                any(Query.class),
                eq(Document.class),
                eq("user_preferences")
        )).thenReturn(
                new Document("theme", "LIGHT")
                        .append("pageSize", 20)
                        .append("emailNotifications",
                                new Document("purchaseApprovals", enabled)
                                        .append("lowStock", enabled)
                                        .append("deliveryDelays", enabled))
        );
    }

    private Document captureUpdate() {
        ArgumentCaptor<Update> captor =
                ArgumentCaptor.forClass(Update.class);

        verify(mongo).upsert(
                any(Query.class),
                captor.capture(),
                eq("user_preferences")
        );

        return captor.getValue().getUpdateObject();
    }
}
