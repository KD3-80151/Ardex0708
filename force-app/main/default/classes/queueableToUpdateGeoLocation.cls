public without sharing class queueableToUpdateGeoLocation implements Queueable, Database.AllowsCallouts {
    List<Id> recordIds;
    String objectType; 

    public queueableToUpdateGeoLocation(List<Id> recordIds, String objectType) {
        this.recordIds = recordIds;
        this.objectType = objectType;
    }

    public void execute(QueueableContext qc) {
        try {
            if (!recordIds.isEmpty()) {
                System.debug('recordIds ===> ' + recordIds);
                Id currentRecordId = recordIds.remove(0);
                System.debug('currentRecordId ===> ' + currentRecordId);
                processRecord(currentRecordId, objectType);
                
                if (!recordIds.isEmpty() && !Test.isRunningTest()) {
                    System.enqueueJob(new queueableToUpdateGeoLocation(recordIds, objectType));
                }
            }
        } catch (Exception e) {
            System.debug('Error ====> ' + e.getMessage());
        }
    }

    public static void processRecord(Id recordId, String objectType) {
        SObject record;
        String query = '';
        String latitudeField;
        String longitudeField;

        if (objectType == 'Visit__c') {
            query = 'SELECT Id, Visit_Address__Street__s, Visit_Address__City__s, Visit_Address__StateCode__s, ' +
                    'Visit_Address__PostalCode__s, Visit_Address__CountryCode__s, ' +
                    'Visit_Address_GeoLocation__Latitude__s, Visit_Address_GeoLocation__Longitude__s ' +
                    'FROM Visit__c WHERE Id = :recordId';
            latitudeField = 'Visit_Address_GeoLocation__Latitude__s';
            longitudeField = 'Visit_Address_GeoLocation__Longitude__s';
        } else if (objectType == 'Project__c') {
            query = 'SELECT Id, Project_Location__Street__s, Project_Location__City__s, Project_Location__StateCode__s, ' +
                    'Project_Location__PostalCode__s, Project_Location__CountryCode__s, ' +
                    'Project_GeoLocation__Latitude__s, Project_GeoLocation__Longitude__s ' +
                    'FROM Project__c WHERE Id = :recordId';
            latitudeField = 'Project_GeoLocation__Latitude__s';
			longitudeField = 'Project_GeoLocation__Longitude__s';
        } else {
            System.debug('Unsupported object type: ' + objectType);
            return;
        }

        List<SObject> results = Database.query(query);
        if (results.isEmpty()) return;

        record = results[0];

        List<String> addressParts = new List<String>();
        if (objectType == 'Visit__c') {
            if (String.isNotBlank((String)record.get('Visit_Address__Street__s'))) addressParts.add((String)record.get('Visit_Address__Street__s'));
            if (String.isNotBlank((String)record.get('Visit_Address__City__s'))) addressParts.add((String)record.get('Visit_Address__City__s'));
            if (String.isNotBlank((String)record.get('Visit_Address__StateCode__s'))) addressParts.add((String)record.get('Visit_Address__StateCode__s'));
            if (String.isNotBlank((String)record.get('Visit_Address__PostalCode__s'))) addressParts.add((String)record.get('Visit_Address__PostalCode__s'));
            if (String.isNotBlank((String)record.get('Visit_Address__CountryCode__s'))) addressParts.add((String)record.get('Visit_Address__CountryCode__s'));
        } else if (objectType == 'Project__c') {
            if (String.isNotBlank((String)record.get('Project_Location__Street__s'))) addressParts.add((String)record.get('Project_Location__Street__s'));
            if (String.isNotBlank((String)record.get('Project_Location__City__s'))) addressParts.add((String)record.get('Project_Location__City__s'));
            if (String.isNotBlank((String)record.get('Project_Location__StateCode__s'))) addressParts.add((String)record.get('Project_Location__StateCode__s'));
            if (String.isNotBlank((String)record.get('Project_Location__PostalCode__s'))) addressParts.add((String)record.get('Project_Location__PostalCode__s'));
            if (String.isNotBlank((String)record.get('Project_Location__CountryCode__s'))) addressParts.add((String)record.get('Project_Location__CountryCode__s'));
        }

        String fullAddress = String.join(addressParts, ', ');

        try {
            String accessToken = Label.mapBoxAccessToken;
            String encodedAddress = EncodingUtil.urlEncode(fullAddress, 'UTF-8');
            String url = 'https://api.mapbox.com/search/geocode/v6/forward?q=' + encodedAddress + '&access_token=' + accessToken;

            HttpRequest req = new HttpRequest();
            req.setEndpoint(url);
            req.setMethod('GET');
            req.setTimeout(60000);

            Http http = new Http();
            HttpResponse res = http.send(req);
            system.debug('res ===> ' + res);

            if (res.getStatusCode() == 200) {
                Map<String, Object> resMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                List<Object> features = (List<Object>) resMap.get('features');

                if (!features.isEmpty()) {
                    Map<String, Object> firstFeature = (Map<String, Object>) features[0];
                    Map<String, Object> geometry = (Map<String, Object>) firstFeature.get('geometry');
                    List<Object> coords = (List<Object>) geometry.get('coordinates');

                    if (coords.size() >= 2) {
                        record.put(longitudeField, (Decimal) coords[0]);
                        record.put(latitudeField, (Decimal) coords[1]);
                        update record;
                        system.debug('record updated ===> ' + record);
                    }
                }
            }
        } catch (Exception e) {
            System.debug('Error during geolocation callout: ' + e.getMessage());
        }
    }
}