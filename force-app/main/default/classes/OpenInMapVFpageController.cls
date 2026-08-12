public with sharing class OpenInMapVFpageController {
    public String origin { get; set; }
    public String destination { get; set; }

    public OpenInMapVFpageController() {
        origin = ApexPages.currentPage().getParameters().get('lat');
        destination = ApexPages.currentPage().getParameters().get('long');
    }
}