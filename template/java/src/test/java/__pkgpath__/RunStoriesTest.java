package __package__;

import static io.cucumber.junit.platform.engine.Constants.GLUE_PROPERTY_NAME;

import org.junit.platform.suite.api.ConfigurationParameter;
import org.junit.platform.suite.api.IncludeEngines;
import org.junit.platform.suite.api.SelectDirectories;
import org.junit.platform.suite.api.Suite;

/** Plays every story in tests/stories/ with the steps in the steps package. */
@Suite(failIfNoTests = false)
@IncludeEngines("cucumber")
@SelectDirectories("tests/stories")
@ConfigurationParameter(key = GLUE_PROPERTY_NAME, value = "__package__.steps")
public class RunStoriesTest {}
