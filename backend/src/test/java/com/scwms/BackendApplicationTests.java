
package com.scwms;

import org.bson.Document;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.jdbc.core.JdbcTemplate;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;

@SpringBootTest(properties = {
		"scwms.gmail.enabled=false",
		"scwms.notifications.enabled=false",
		"scwms.scheduling.enabled=false",
		"scwms.bootstrap.email=",
		"scwms.bootstrap.password="
})
@EnabledIfSystemProperty(
		named = "scwms.integration.tests",
		matches = "true"
)
class BackendApplicationTests {

	@Autowired
	private JdbcTemplate jdbc;

	@Autowired
	private MongoTemplate mongo;

	@Test
	void contextLoads() {

		Integer sqlResult =
				jdbc.queryForObject("SELECT 1", Integer.class);

		assertEquals(1, sqlResult);

		Long employeeCount = jdbc.queryForObject(
				"SELECT COUNT(*) FROM employees",
				Long.class
		);

		assertNotNull(employeeCount);

		System.out.println(
				"SQL connection verified successfully."
		);

		Document mongoResult =
				mongo.executeCommand(new Document("ping", 1));

		assertEquals(
				1.0,
				((Number) mongoResult.get("ok")).doubleValue()
		);

		mongo.getCollection("user_preferences")
				.countDocuments();

		System.out.println(
				"MongoDB connection verified successfully."
		);
	}
}
