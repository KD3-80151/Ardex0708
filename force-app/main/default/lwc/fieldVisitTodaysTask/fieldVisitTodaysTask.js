import { LightningElement, track, wire,api } from 'lwc';
import NoTasksImg from '@salesforce/resourceUrl/NoTasksImg';
import getTodayVisitData from '@salesforce/apex/FieldVisitTodaysTaskController.getDataOnLoad';
import createDayVisit from '@salesforce/apex/FieldVisitTodaysTaskController.createDayVisit';
import updateVisitDetails from '@salesforce/apex/FieldVisitTodaysTaskController.updateVisitDetails';
import updateVisitOutput from '@salesforce/apex/FieldVisitTodaysTaskController.updateVisitOutput';
import updateVisitFeedback from '@salesforce/apex/FieldVisitTodaysTaskController.updateVisitFeedback';
import createUploadSession1 from '@salesforce/apex/FieldVisitTodaysTaskController.createUploadSession1';
import getAllPickListVal from '@salesforce/apex/FieldVisitTodaysTaskController.getAllPickListVal';
import createUploadSession from '@salesforce/apex/folderFileManagerController.createUploadSession';
import updateOppOrProjectStage from '@salesforce/apex/FieldVisitTodaysTaskController.updateOppOrProjectStage';
import uploadChunk from '@salesforce/apex/folderFileManagerController.uploadChunk';
import createSubDocumentWithPublicLink from '@salesforce/apex/folderFileManagerController.createSubDocumentWithPublicLink';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from "lightning/navigation";
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import { refreshApex } from '@salesforce/apex';

import TASK_OBJECT from '@salesforce/schema/Task';
import SUBJECT_FIELD from '@salesforce/schema/Task.Subject';
import STATUS_FIELD from '@salesforce/schema/Task.Status';
import SUB_STATUS_FIELD from '@salesforce/schema/Task.TaskSubtype';
import WHATID_FIELD from '@salesforce/schema/Task.WhatId';
import FileUpload from '@salesforce/resourceUrl/FileUpload';

export default class FieldVisitTodaysTask extends NavigationMixin(LightningElement) {
    img = FileUpload;
    @track allowVisitScreenOpen = false;
    @track uploadMessage = '';
    @track noTasksImg = NoTasksImg;
    @track mainScreen = true;
    @track visitSvreen = false;
    @track showNoTasksMessage = true;
    @track currentDateString = '';
    @track showButtons = false;
    @track selectedTab = 'Activities';
    @track beatMap = new Map();
    @track labelParts = [];
    @track beatTypeList = [];
    @track emailData;
    @track paginatedEmails;
    @track relVisits;
    @track paginatedRelVisits;
    @track docs;
    @track paginatedDocs;
    @track visitToContentVersionsMap;
    @track mapOfVisits;
    @track subDocumentRec;
    @track docPreview = false;
    @track disableStartDay = false;
    @track disableEndDay = true;
    @track visualforceUrl;
    @track watchId;
    @track visitFeedback = '';
    @track url = '';
    @track showMobileRouteMap = false;
    @track selectedFile;
    @track selectedDocumentId;
    @track showDocs = false;
    @track isUploadDisabled = false;
    @track tabs = [
        { id: '1', label: 'Activities' },
        { id: '2', label: 'Emails' },
        { id: '3', label: 'Past Visits' },
        { id: '4', label: 'Documents' },
        { id: '5', label: 'Sample' },
        { id: '6', label: 'Opportunity' }
    ];

    @track showActionPopup = false;
    @track selectedAction = '';
    @track showVisitFeedbackPopup = false;
   get actionOptions() {
    const options = [];

    const v = this.visitRecord;

    // Only allow after Check-In
    if (!v.disableBeforeCheckIn) {

        // Log Activity
        options.push({ label: 'Log Activity', value: 'loganActivity' });

        // Opportunity
        if (v.showOppBtn) {
            options.push({ label: 'Opportunity', value: 'createOpp' });
        }

        // Sample
        if (v.showSampleButton) {
            options.push({ label: 'Sample', value: 'createSample' });
        }

        // Upload (always allowed after check-in)
        options.push({ label: 'Upload', value: 'uploadPictures' });

        // Visit Feedback
        options.push({ label: 'Visit Feedback', value: 'visitFeedBack' });

        // Project Stage
        if (v.showProjectStage) {
            options.push({ label: 'Project Stage', value: 'projectStage' });
        }

        // Site Status
        if (v.isProject && !this.isSiteReady) {
            options.push({ label: 'Site Status', value: 'siteStatus' });
        }

        // Visit Output (always at end)
        options.push({ label: 'Visit Output', value: 'visitOutput' });
    }

    return options;
}

    handleCheckoutClick(event) {
        this.showActionPopup = true;
    }

    handleActionChange(event) {
    this.selectedAction = event.detail.value;

    const fakeEvent = {
        target: {
            name: this.selectedAction,
            id: this.visitRecord.Id
        }
    };

    switch (this.selectedAction) {
        case 'createSample':
            this.openSamplePopup(fakeEvent);
            break;

        case 'visitOutput':
            this.openOutcomeStatus(fakeEvent);
            break;

        case 'projectStage':
            this.updateOppOrProjStage(fakeEvent);
            break;
        default:
            this.updateVisitRecord(fakeEvent);
    }

    //this.showActionPopup = false;
}

    closeActionPopup() {
        this.showActionPopup = false;
        this.selectedAction = '';
    }

   reopenActionPopup() {
        debugger;
        this.selectedAction = '';
        this.showActionPopup = true;
        this.mainScreen = false;
        this.visitSvreen = true;

    }

    @track visitButtons = { "loganActivity": false, uploadPictures: false, createOpp: false, visitFeedBack: false, callLog: false };

    @track visitRecord = {};
    @track tasks = [];
    @track activities;
    @track paginatedTasks;
    @track isDesktop = false;

    @track visitToSamples;
    @track samples;
    @track paginatedSamples;
    @track showSample = false;

    @track visitToOpportunities;
    @track opportunities;
    @track paginatedOpportunities;
    @track showOpps = false;
    @track onLoadVisitData = false;
    @track showNewOpportunityScreen = false;
    @track isLoading = false;
    @track isCtsUser = false;
    CHUNK_SIZE = 2 * 1024 * 1024;
    handleRowClick(event) {
        const recordId = event.currentTarget.dataset.id;
        // window.open('/' + recordId, '_blank');
        // window.location.href = '/' + recordId;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                actionName: 'view'
            }
        });
    }

    handleClickName(event) {
        const recordId = event.currentTarget.dataset.id;
        // const url = `/lightning/r/${recordId}/view`;
        // window.open(url, '_blank');
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                actionName: 'view'
            }
        });
    }


    get isUploadButtonDisabled() {
        return this.isUploadDisabled || !this.selectedFile;
    }

    connectedCallback() {
        this.onLoadVisitData = true;
        window.addEventListener('resize', this.checkScreenSize.bind(this));
        this.visualforceUrl = '/apex/mapBoxLocation';
        this.updateTabClasses();
        this.checkScreenSize();
        this.getAllPicklistValues();
    }
    disconnectedCallback() {
        window.removeEventListener('resize', this.checkScreenSize.bind(this));
    }
    checkScreenSize() {
        debugger;
        this.isDesktop = window.innerWidth >= 768;
    }
    redirectToCreateVisitComp() {
        debugger;
        window.location.href = '/lightning/n/Service_Request?c__key=todaysTask';
    }
    loadVisitRouteMap(event) {
        let locations = [];
        if (this.todayDayVisitRec && this.todayDayVisitRec.Start_Location__Latitude__s && this.todayDayVisitRec.Start_Location__Longitude__s) {
            locations.push({ name: "Start Location", coords: [this.todayDayVisitRec.Start_Location__Longitude__s, this.todayDayVisitRec.Start_Location__Latitude__s], isStartLocation: true });
        }
        const visitLocations = this.todayVisits.filter(visit => visit.Visit_Address_GeoLocation__Latitude__s && visit.Visit_Address_GeoLocation__Longitude__s).map(visit => ({ id: visit.Id, name: visit.relatedName, coords: [visit.Visit_Address_GeoLocation__Longitude__s, visit.Visit_Address_GeoLocation__Latitude__s] }));
        if (locations.length > 0 && visitLocations.length > 0) {
            const getDistance = (coord1, coord2) => {
                const [lon1, lat1] = coord1;
                const [lon2, lat2] = coord2;
                const R = 6371;
                const dLat = (lat2 - lat1) * Math.PI / 180;
                const dLon = (lon2 - lon1) * Math.PI / 180;
                const a =
                    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
                    Math.cos(lat1 * Math.PI / 180) * Math.cos(lat2 * Math.PI / 180) *
                    Math.sin(dLon / 2) * Math.sin(dLon / 2);
                const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
                return R * c;
            };

            let sortedLocations = [];
            let remainingLocations = [...visitLocations];
            let currentLocation = locations[0];
            while (remainingLocations.length > 0) {
                let nearestIndex = 0;
                let nearestDistance = getDistance(currentLocation.coords, remainingLocations[0].coords);
                for (let i = 1; i < remainingLocations.length; i++) {
                    const distance = getDistance(currentLocation.coords, remainingLocations[i].coords);
                    if (distance < nearestDistance) {
                        nearestDistance = distance;
                        nearestIndex = i;
                    }
                }
                sortedLocations.push(remainingLocations[nearestIndex]);
                currentLocation = remainingLocations[nearestIndex];
                remainingLocations.splice(nearestIndex, 1);
            }
            locations = [...locations, ...sortedLocations];
        } else {
            locations = [...locations, ...visitLocations];
        }
        setTimeout(() => {
            const iframe = this.template.querySelector('iframe');
            if (iframe && iframe.contentWindow) { iframe.contentWindow.postMessage({ type: 'SEND_LOCATIONS', locations }, '*'); }
        }, 1000);
    }

    loadVisitMap(event) {
        const locations = [];
        const startLng = this.todayDayVisitRec?.Start_Location__Longitude__s;
        const startLat = this.todayDayVisitRec?.Start_Location__Latitude__s;
        if (startLng && startLat) { locations.push({ name: 'Start Location', coords: [startLng, startLat], isStartLocation: true }); }
        const visitLng = this.visitRecord?.Visit_Address_GeoLocation__Longitude__s;
        const visitLat = this.visitRecord?.Visit_Address_GeoLocation__Latitude__s;
        const visitName = this.visitRecord?.relatedName || this.visitRecord?.Name || 'Visit Location';
        if (visitLng && visitLat) { locations.push({ name: visitName, coords: [visitLng, visitLat] }); }
        if (locations.length > 0) {
            setTimeout(() => {
                const iframe = this.template.querySelector('iframe');
                if (iframe?.contentWindow) {
                    iframe.contentWindow.postMessage({ type: 'SEND_LOCATIONS', locations, options: { showRoute: locations.length > 1, zoomToFit: true } }, '*');
                }
            }, 1000);
        }
    }

    openMobileRouteMap() {
        this.showMobileRouteMap = true;
    }
    closeMobileRouteMap() {
        this.showMobileRouteMap = false;
    }
    @track showVisitButton = true;
    handleDateChange(event) {
        debugger;
        this.labelParts = event.detail.message;
        const todayDate = new Date();
        const dateStr = this.labelParts[0];
        const actualDate = new Date(dateStr);
        const formattedDate = actualDate.getFullYear() + '-' + String(actualDate.getMonth() + 1).padStart(2, '0') + '-' + String(actualDate.getDate()).padStart(2, '0');
        this.selectedDate = formattedDate;
        todayDate.setHours(0, 0, 0, 0);
        actualDate.setHours(0, 0, 0, 0);
        this.showVisitButton = actualDate >= todayDate;
        console.log('selectedDate ===> ' + this.selectedDate);
        this.currentDateString = this.labelParts.join(' - ');
        this.showButtons = this.currentDateString.includes('Today') ? true : false;
        this.getVisits();
    }
    openInMap(event) {
        event.preventDefault();
        const currentVisitId = event.target.dataset.id;
        const currentVisit = this.todayVisits.find(visit => visit.Name == currentVisitId);
        const destination = currentVisit.Visit_Address_GeoLocation__Latitude__s + ',' + currentVisit.Visit_Address_GeoLocation__Longitude__s;
        if (navigator.geolocation) {
            const watchId = navigator.geolocation.watchPosition(
                (position) => {
                    const origin = `${position.coords.latitude},${position.coords.longitude}`;
                    navigator.geolocation.clearWatch(watchId);
                    const googleMapsUrl = `https://www.google.com/maps/dir/?api=1&origin=${origin}&destination=${destination}&travelmode=driving`;
                    const a = document.createElement('a');
                    a.href = googleMapsUrl;
                    a.target = '_blank';
                    a.rel = 'noopener noreferrer';
                    a.click();
                },
                (error) => {
                    console.error('Geolocation error:', error);
                    if (error.code === error.PERMISSION_DENIED) this.showToast('Location Required', 'Enable Location and restart the app!', 'error');
                }, { enableHighAccuracy: true, timeout: 20000, maximumAge: 0 }
            );
        }
        // const origin = '13.1391,77.4787';
        // const destination = '13.0075,77.5695';
        // const googleMapsUrl = `https://www.google.com/maps/dir/?api=1&origin=${origin}&destination=${destination}&travelmode=driving`;
        // window.open(googleMapsUrl, '_blank');
        // this[NavigationMixin.Navigate]({
        //     type: 'standard__webPage',
        //     attributes: {
        //         url: googleMapsUrl
        //     }
        // }, true);
    }
    get mapMarkers() {
        return this.todayVisits.map(v => ({ location: { Latitude: v.Visit_Address_GeoLocation__Latitude__s, Longitude: v.Visit_Address_GeoLocation__Longitude__s }, title: v.relatedName }));
    }
    get hasRelatedVisits() {
        return this.relVisits.length > 0;
    }

    get hasDocs() { return Array.isArray(this.docs) && this.docs.length > 0; }

    objByField = {
        StageName: 'Opportunity',
        Output_Status__c : 'Visit__c',
        // Origin: 'Project__c'
    };
    @track oppStageOptions = [];
    @track projectStageOptions = [];
    @track showOppProjStageUpdate = false;
    @track outputStatusOptions = [];
    @track visitToUpdate = {};
    visitToUpdateChange(event){
        const {name,value} = event.target;
        this.visitToUpdate[name] = value;
    }
    get showOutcomeSummary() {
        return this.visitToUpdate.Output_Status__c === 'Completed' || this.visitToUpdate.Output_Status__c === 'Cancelled' || this.visitToUpdate.Output_Status__c === 'Follow-up';
    }
    get showAmendReason() {
        return this.visitToUpdate.Output_Status__c === 'Postponed';
    }
    get showFollowUp() {
        return this.visitToUpdate.Output_Status__c === 'Follow-up';
    }
    updateOutputVisit(event){
        debugger;
        if(!this.visitToUpdate.Output_Status__c){
            this.showToast('Error', 'Please enter Output Status!!!', 'error');
            return;
        }
        const now = new Date();
        if (this.visitToUpdate.Output_Status__c === 'Postponed') {
            if (!this.visitToUpdate.Next_Visit_Date__c || new Date(this.visitToUpdate.Next_Visit_Date__c) <= now || !this.visitToUpdate.Ammend_Reason__c) {
                this.showToast('Fill All Required Fields', 'Ensure Next Visit Date is greater than today.', 'error');
                return;
            }
        }
        if (this.visitToUpdate.Output_Status__c === 'Follow-up') {
            if (!this.visitToUpdate.Follow_up_Date_Time__c || new Date(this.visitToUpdate.Follow_up_Date_Time__c) <= now || !this.visitToUpdate.Outcome_Summary__c) {
                this.showToast('Fill All Required Fields', 'Ensure Follow-up Date is greater than today.', 'error');
                return;
            }
        }
        if ( this.visitToUpdate.Output_Status__c === 'Cancelled' || this.visitToUpdate.Output_Status__c === 'Completed' ) {
            if (!this.visitToUpdate.Outcome_Summary__c) {
                this.showToast( 'Fill All Required Fields', 'Outcome Summary is required.', 'error' );
                return;
            }
        }
        const visitId = this.visitRecord?.Id;
        console.log('visitId ===> ' + visitId);
        if(visitId){
            this.visitToUpdate = {...this.visitToUpdate, Id: visitId, Visit_Date_Time__c: this.visitRecord.Follow_up_Date_Time__c, Visit_Created_From__c: 'Automation', Visit_Type__c: this.visitRecord?.Visit_Type__c, OwnerId: this.visitRecord?.OwnerId,
                Visit_Address__Street__s: this.visitRecord?.Visit_Address__Street__s, Visit_Address__City__s: this.visitRecord?.Visit_Address__City__s, Visit_Address__StateCode__s: this.visitRecord?.Visit_Address__StateCode__s, Visit_Address__PostalCode__s: this.visitRecord?.Visit_Address__PostalCode__s, Visit_Address__CountryCode__s: this.visitRecord?.Visit_Address__CountryCode__s,
                Lead__c: this.visitRecord?.Lead__c, Opportunity__c: this.visitRecord?.Opportunity__c, Case__c: this.visitRecord?.Case__c, Project__c: this.visitRecord?.Project__c, Sample_Demo__c: this.visitRecord?.Sample_Demo__c, Account__c: this.visitRecord?.Account__c
            };
            // this.visitToUpdate.Visit_Status__c = this.visitToUpdate.Output_Status__c == 'Completed' ? 'Completed' : this.visitToUpdate.Output_Status__c == 'Postponed' ? 'Postponed' : this.visitToUpdate.Output_Status__c == 'Follow-up' ? 'Follow-up' : this.visitToUpdate.Output_Status__c == 'Cancelled' ? 'Cancelled' : 'Accepted';
            updateVisitOutput({visitRec: this.visitToUpdate})
            .then(result => {
                this.showToast('Success', 'Output Status Updated!!', 'success');
                this.visitToUpdate.Follow_up_Date_Time__c = '';
                this.visitToUpdate.Outcome_Summary__c = '';
                this.openOutcomeStatusPopup = false;
                this.showActionPopup = false;
                this.selectedAction = '';
                this.mainScreen = true;
                this.visitSvreen = false;

                this.getVisits();
            })
            .catch(error => {
                console.log('error ===> ' + error);
            });
        }
    }
    updateOppOrProjStage(event){
        debugger;
        const { name, id } = event.target;
        const actualId = this.todayVisits.find(visit => id.includes(visit.Id));
        this.showOppProjStageUpdate = true;
    }
    closeOppProjStageUpdate(){
        this.showOppProjStageUpdate = false;
    }
    handleSuccess() {
        const msg = this.visitRecord?.isOpportunity ? 'Opportunity updated successfully' : 'Project updated successfully';
        this.showToast('Success', msg, 'success');
        this.closeOppProjStageUpdate();
        this.reopenActionPopup(); 
    }
    handleSave() {
        const form = this.template.querySelector('.editForm');
        if (form) {
            form.submit();
        }
    }
    handleError(event) {
        this.showToast('Error', event.detail.message, 'error');
    }
    getAllPicklistValues() {
        getAllPickListVal({ ObjectByField: this.objByField })
        .then(result => {
            debugger;
            this.oppStageOptions = this.mapToLabelValuePair(result['StageName']);
            this.outputStatusOptions = this.mapToLabelValuePair(result['Output_Status__c']);
        })
        .catch(error => {
            console.error('Error==>' + error);
        });
    }
    mapToLabelValuePair(values) {
        return values.map(value => ({
            label: value, value: value
        }));
    }
    @track oppStage = '';
    handleStageChange(event){
        const {name,id,value} = event.target;
        this.oppStage = name === 'Opportunity' && value != null ? value : '';
    }
    saveOppProjStageUpdate(event){
        // updateOppOrProjectStage
    }
    @track openOutcomeStatusPopup = false;
    openOutcomeStatus(event){
        this.openOutcomeStatusPopup = true;
    }
    closeOutcomeStatus(){
        this.openOutcomeStatusPopup = false;
         this. reopenActionPopup();
    }
  
    @track todayVisits = [];
    @track todayDayVisitRec = {};
    @track selectedDate = new Date();
    @track hasStartLocation = false;
    @track hasTodayVisits = false;
    getVisits() {
        debugger;
        getTodayVisitData({ selectedDate: this.selectedDate })
            .then((data) => {
                debugger;
                this.todayDayVisitRec = data?.todayDayVisitRec || {};
                this.disableStartDay = !!this.todayDayVisitRec.Start_Date__c;
                this.disableEndDay = !!this.todayDayVisitRec.End_Date__c;
                this.showVisitButton = this.disableEndDay == false ? true : false;
                this.mapOfVisits = data.mapOfVisits ? data.mapOfVisits : {};
                this.subDocumentRec = data.visitToSubDocuments ? data.visitToSubDocuments : {};
                this.visitToSamples = data.visitToSamples ? data.visitToSamples : {};
                this.visitToOpportunities = data.visitToOpportunities ? data.visitToOpportunities : {};
                this.visitToContentVersionsMap = data.visitToContentVersionsMap ? data.visitToContentVersionsMap : {};
                this.isCtsUser = data?.isCtsUser;
                this.todayVisits = Array.isArray(data?.todayVisits)
                    ? data.todayVisits.map(visit => {
                        const visitDate = new Date(visit.Visit_Date_Time__c);
                        const visitCreatedDate = new Date(visit.CreatedDate);
                        const now = new Date();
                        const hoursDiff = (now - visitCreatedDate) / (1000 * 60 * 60);
                        const isWithin24Hours = hoursDiff <= 24;
                        const showProjectStageId = visit.Project__c || visit.Lead__r?.Project__c || visit.Opportunity__r?.Project__c || visit.Sample_Demo__r?.Opportunity__r?.Project__c || visit.Case__r?.Opportunity__r?.Project__c || visit.Case__r?.Sample_Demo__r?.Opportunity__r?.Project__c || visit.Case__r?.Project__c || null;
                        const showProjectStage = !!showProjectStageId;
                        console.log(' showProjectStageId ===> ' + showProjectStageId + '----> showProjectStage ' + showProjectStage);
                        return {
                            ...visit, Night_Stay__c: visit.Night_Stay__c ? 'Yes' : 'No',
                            relVisits: this.mapOfVisits[visit.Id] != undefined ? this.mapOfVisits[visit.Id].filter(item => item.Id != visit.Id) : undefined,
                            docs: this.subDocumentRec[visit.Id] != undefined ? this.subDocumentRec[visit.Id] : undefined,
                            showAcceptButton: visit.Visit_Status__c === 'Requested', disableCheckIn: visit.Check_In_Time__c ? true : false, disableCheckOut: visit.Check_Out_Time__c ? true : false,
                            showRejectButton: visit.Visit_Status__c === 'Requested' && visit.Visit_Status__c !== 'Accepted' && isWithin24Hours, disableBeforeCheckIn: visit.Check_In_Time__c ? false : true,
                            isCancelledOrCompletedVisit: visit.Visit_Status__c === 'Cancelled' || visit.Visit_Status__c === 'Completed', showStartVisit: visit.Visit_Status__c === 'Accepted' || visit.Visit_Status__c === 'Rejected' ? true : false,
                            showCheckInCheckOut: visitDate.toDateString() === now.toDateString() && visit.Visit_Status__c !== 'Cancelled' && visit.Visit_Status__c !== 'Completed' ? true : false,
                            statusCss: visit.Visit_Status__c === 'Requested' ? 'redColor commonCss' : visit.Visit_Status__c === 'Accepted' ? 'orangeColor commonCss' : visit.Visit_Status__c === 'Completed' ? 'greenColor commonCss' : visit.Visit_Status__c === 'Cancelled' ? 'blackColor commonCss' : 'blueColor commonCss',
                            visitTime: visitDate.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit', hour12: true }),
                            relatedName: visit.Account__c ? visit.Account__r.Name : visit.Lead__c ? visit.Lead__r.Name : visit.Opportunity__c ? visit.Opportunity__r.Name : visit.Project__c ? visit.Project__r.Name : visit.Sample_Demo__c ? visit.Sample_Demo__r.Name : visit.Case__c ? visit.Case__r?.CaseNumber : visit.Name,
                            relatedId: visit.Account__c ? visit.Account__c : visit.Lead__c ? visit.Lead__c : visit.Opportunity__c ? visit.Opportunity__c : visit.Project__c ? visit.Project__c : visit.Sample_Demo__c ? visit.Sample_Demo__c : visit.Case__c ? visit.Case__c : visit.Id,
                            showOppBtn: (visit.Lead__c || visit.Account__c) ? true : false, isOpportunity: visit.Opportunity__c ? true : false, isProject: visit.Project__c ? true : false, showSampleButton: visit.Lead__c || visit.Opportunity__c || visit.Account__c ? true : false, isConverted: visit?.Lead__r?.isConverted ? true : false,
                            siteStatus:visit.Project__c?visit.Project__r.Site_Status__c:null, showProjectStageId, showProjectStage,showAcceptReject:visit.Visit_Created_From__c?.includes('Self')?true:false,
                            accountApproved:visit.Account__c!=null?visit.Account__r.Finance_Approval_Status__c=='Approved':false,
                        };
                    })
                    : [];
                this.showNoTasksMessage = this.todayVisits.length === 0;
                this.hasTodayVisits = this.todayVisits.length > 0;
                this.visitRecord = this.todayVisits.find( visit => !!visit.Check_In_Time__c && !visit.Check_Out_Time__c) || {};;
                console.log('this.visitRecord ===> ' + JSON.stringify(this.visitRecord));
                if(this.onLoadVisitData && this.visitRecord?.Id != null  &&
    !this.todayVisits.some(
        v => v.Check_In_Time__c && !v.Check_Out_Time__c
    )){
                    this.formatTabsData();
                    // this.mainScreen = false;
                    //  this.visitSvreen = true;
                }else{
                    this.formatTabsData();
                    // this.mainScreen = true;
                    // this.visitSvreen = false;
                }
                if(this.isCtsUser){
                    this.tabs = [
                        { id: '1', label: 'Activities' },
                        { id: '2', label: 'Emails' },
                        { id: '3', label: 'Past Visits' },
                        { id: '4', label: 'Documents' },
                        { id: '5', label: 'Sample' },
                    ];
                }
                this.updateTabClasses();
                // this.loadVisitRouteMap();
            })
            .catch((error) => {
                console.log('Error:', JSON.stringify(error));
            });
    }

    @track showRejectPopup = false;
    @track rejectReason = '';
    @track selectedVisitId = '';
    @track parentId = '';
    openRejectPopUp(event) {
        debugger;
        const { id } = event.target;
        const actualId = this.todayVisits.find(visit => id.includes(visit.Id));
        this.selectedVisitId = actualId ? actualId.Id : '';
        this.showRejectPopup = true;
    }

    acceptRejectVisit(event) {
        debugger;
        const { name, id } = event.target;
        if (name === 'Cancelled' && !this.rejectReason) {
            this.showToast('Reject Reason Required', 'Please enter the reason for rejecting the visit!!', 'error');
            return;
        } else if (name === 'Ammend' && !this.ammendReason && !this.ammendDateTime) {
            this.showToast('Ammend Reason & Date Required', 'Please enter date and reason!!', 'error');
            return;
        }
        const actualId = this.todayVisits.find(visit => id.includes(visit.Id));
        const visitId = name === 'Cancelled' ? this.selectedVisitId : actualId ? actualId.Id : '';
        const reason = name === 'Ammend' ? this.ammendReason : this.rejectReason;
        if (id && name) {
            this.updateVisitData(null, null, visitId, name, reason, this.ammendDateTime);
        }
        this.rejectReason = '';
        this.ammendDateTime = null;
        this.ammendReason = '';
        this.showAmmendPopUp = false;
        this.showRejectPopup = false;
    }

    handleChange(event) {
        const { name, value } = event.target;
        if (name === 'ammendDateTime') {
            const selectedDate = new Date(value);
            const today = new Date();
            today.setHours(0, 0, 0, 0);
            selectedDate.setHours(0, 0, 0, 0);
            if (selectedDate <= today) {
                this.showToast('Invalid Date', 'Please select a date after today.', 'error');
                this.ammendDateTime = '';
            } else {
                this.ammendDateTime = value;
            }
        }
        this.rejectReason = name === 'rejectReason' ? value : '';
        this.ammendReason = name === 'ammendReason' ? value : '';
        console.log(' rejectReason ===> ' + this.rejectReason);
    }
    hideRejectPopup() {
        this.rejectReason = '';
        this.showRejectPopup = false;
    }
    @track showAmmendPopUp = false;
    @track ammendReason = '';
    @track ammendDateTime;
    @track showOppCreationConfirmation = false;
    openAmmendPopUp(event) {
        debugger;
        const id = event.target.id;
        const actualId = this.todayVisits.find(visit => id.includes(visit.Id));
        this.selectedVisitId = actualId ? actualId.Id : '';
        this.showAmmendPopUp = true;
    }
    hideAmmendPopup() {
        debugger
        this.ammendReason = '';
        this.showAmmendPopUp = false;
    }
    @track showSpinner = false;
    updateLatLong(event) {
        debugger;
        this.showSpinner = true;
        const name = event.target.name;
        if (navigator.geolocation) {
            const watchId = navigator.geolocation.watchPosition(
                (position) => {
                    const { latitude, longitude, accuracy } = position.coords;
                    console.log('latitude ===> ' + latitude);
                    console.log('longitude ===> ' + longitude);
                    if (latitude && longitude && name) {
                        navigator.geolocation.clearWatch(watchId);
                        this.disableStartDay = true;
                        this.disableEndDay = name === 'endDay' ? true : this.disableEndDay;
                        createDayVisit({ latitude: latitude, longitude: longitude, typeOfLocation: name })
                            .then(() => {
                                this.showSpinner = false;
                                this.getVisits();
                                // this.showToast('Day Visit Saved Successfully', 'The day visit plan has been successfully saved', 'success');
                            })
                            .catch((error) => {
                                this.showSpinner = false;
                                this.showToast('Location Required', 'Enable Location and restart the app!!!', 'error');
                                console.error('Error sending location to Apex:', error);
                            });
                    }
                },
                (error) => {
                    this.showSpinner = false;
                    console.error('Geolocation error:', error);
                    if (error.code === error.PERMISSION_DENIED) this.showToast('Location Required', 'Enable Location and restart the app!', 'error');
                }, { enableHighAccuracy: true, timeout: 20000, maximumAge: 0 }
            );
        }
        // if (this.showSpinner) {
        //     setTimeout(() => {
        //         this.showSpinner = false;
        //         this.showToast('Location Required', 'Enable Location and restart the app!!!', 'error');
        //     }, 4000);
        // }
    }

    updateVisit(event) {
        debugger;
        const { name, id } = event.target;
        const actualId = this.todayVisits.find(visit => id.includes(visit.Id));
        const currentlyHasCheckInVisit = this.todayVisits.some(visit => visit.Check_In_Time__c && !visit.Check_Out_Time__c);
        if(currentlyHasCheckInVisit && name === 'checkIn'){
            this.showToast('Error', 'Kindly Check-Out your previous visit to begin this visit!!', 'error');
            return;
        }
        if(name === 'checkOut' && !this.visitRecord.Output_Status__c){
            this.showToast('Error', 'Kindly Fill Visit Output before Check-Out', 'error');
            return;
        }
        console.log('actualId ===> ' + actualId.Id);    
        if (navigator.geolocation) {
            const watchId = navigator.geolocation.watchPosition(
                (position) => {
                    const { latitude, longitude, accuracy } = position.coords;
                    console.log('latitude ===> ' + latitude);
                    console.log('longitude ===> ' + longitude);
                    if (latitude && longitude && name && actualId.Id) {
                        navigator.geolocation.clearWatch(watchId);
                        this.visitRecord = {
                            ...this.visitRecord,
                            disableCheckIn: name === 'checkIn' ? true : this.visitRecord.disableCheckIn,
                            disableCheckOut: name === 'checkOut' ? true : name === 'checkIn' ? false : this.visitRecord.disableCheckOut,
                            disableBeforeCheckIn: name === 'checkOut' ? true : name === 'checkIn' ? false : this.visitRecord.disableCheckOut
                        };
                        this.updateVisitData(latitude, longitude, actualId.Id, name, null, null);
                    }
                },
                (error) => {
                    console.error('Geolocation error:', error);
                    if (error.code === error.PERMISSION_DENIED) this.showToast('Location Required', 'Enable Location and restart the app!', 'error');
                }, { enableHighAccuracy: true, timeout: 20000, maximumAge: 0 }
            );
        }
    }

    updateVisitData(lat, lon, actualId, name, rejectReason, ammendDateTime) {
        updateVisitDetails({ latitude: lat, longitude: lon, visitId: actualId, typeOfLocation: name, rejectReason: rejectReason, ammendDateTime: ammendDateTime })
            .then(() => {
                this.getVisits();
            })
            .catch((error) => {
                this.showToast('Location Required', 'Enable Location and restart the app!!!', 'error');
                console.error('Error sending location to Apex:', error);
            });
    }

    // Please do not make any changes in this renderedCallback
    renderedCallback() {
        if (this.hasRendered) {
            return;
        }
        this.hasRendered = true;
        const style = document.createElement('style');
        style.innerText = `
            .slds-map:before {
                padding-top: 0 !important;
            }
            .slds-map {
            min-width: 0 !important;
            }
            .slds-map iframe {
            border-radius: 8px !important;
            }
        `;
        this.template.appendChild(style);
    }

    updateVisitRecord(event) {
        debugger;
        this.showActionPopup = false;
        const { name, id } = event.target;
        const actualId = this.todayVisits.find(visit => id.includes(visit.Id));
        console.log('actualId ===> ' + actualId.Id);
        console.log('Visit record ===> ' + JSON.stringify(actualId));
        this.selectedVisitId = actualId;

        if (name == 'loganActivity' || name == 'callLog') {
            // Use NavigationMixin to navigate to the Task creation page
            this[NavigationMixin.Navigate]({
                type: 'standard__objectPage',
                attributes: {
                    objectApiName: 'Task',
                    actionName: 'new'
                },
                state: {
                    defaultFieldValues: this.getDefaultFieldValues(name),
                    navigationLocation: 'RELATED_LIST'
                }
            });
            debugger;
            //this.showActionPopup = true;
             this.reopenActionPopup();
            
        } else if (name == 'createOpp') {
            if(this.visitRecord.Account__c!=null){
                this.showNewOpportunityScreen = true;
            }else{
                this.showOppCreationConfirmation = true;
            }

            //     this[NavigationMixin.Navigate]({
            //     type: 'standard__objectPage',
            //     attributes: {
            //         objectApiName: 'Opportunity',
            //         actionName: 'new'
            //     },
            //     state: {
            //         defaultFieldValues: encodeDefaultFieldValues({
            //             Name: '',
            //             StageName: 'New',
            //             Visit_Id__c : this.selectedVisitId.Id
            //         }),
            //         useRecordTypeCheck: 'true',
            //         navigationLocation: 'RELATED_LIST'
            //     }
            // });

        } else if (name == 'visitFeedBack') {
            this.visitButtons.visitFeedBack = true;
        } else if (name == 'uploadPictures') {
            const isChannelPartner = this.selectedVisitId &&
                                 this.selectedVisitId.Account__c &&
                                 this.selectedVisitId.Account__r &&
                                 this.selectedVisitId.Account__r.RecordType &&
                                 this.selectedVisitId.Account__r.RecordType.DeveloperName === 'Channel_partner';

            if (isChannelPartner) {
                if (this.isDesktopAgent()) { 
                    const url = `/lightning/r/${this.selectedVisitId.Account__c}/view`;
                    window.open(url, '_blank');
                } else {
                    // Mobile Agent: Use NavigationMixin
                    this[NavigationMixin.Navigate]({
                        type: 'standard__recordPage',
                        attributes: {
                            recordId: this.selectedVisitId.Account__c, 
                            actionName: 'view'
                        }
                    });
                }
            } else {
                this.visitButtons.uploadPictures = true;
            }
            // this.visitButtons.uploadPictures = true;
        }
        this.refreshVisitData();
        
    }

    isDesktopAgent() {
        const userAgent = navigator.userAgent;
        // Regex to check for common mobile user agents
        const mobileRegex = /Mobi|Android|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i;
        
        // If the user agent does NOT match the mobile regex, we assume it's a desktop.
        return !mobileRegex.test(userAgent);
    }

    handleUploadFinished(event) {
        debugger;
        this.showToast('Success', 'Files uploaded successfully', 'success');
        this.handleCancel();

    }

    /* File Upload functions */
    handleFileChange(event) {
        debugger;
        this.selectedFile = event.target.files[0];
        this.showButton = true;
    }

    async handleUpload(event) {
        debugger;
        this.isLoading = true;
        if (!this.selectedFile) {
            return;
        }
        //this.hideModalBox();
        this.uploadMessage = 'Creating upload session...';
        this.isUploadDisabled = true;
        try {
            this.selectedDocumentId = await createUploadSession1({ fileName: this.visitRecord.Name + ' - ' + this.selectedFile.name, visitId: this.selectedVisitId.Id });
            const uploadUrl = await createUploadSession({ fileName: this.visitRecord.Name + ' - ' + this.selectedFile.name, folderId: this.selectedDocumentId });
            await this.uploadFileInChunks(uploadUrl);
            this.uploadMessage = 'Upload complete!';

        } catch (error) {
            console.error(error);
            this.uploadMessage = 'Upload failed: ' + (error.body ? error.body.message : error.message);
        } finally {
            this.isUploadDisabled = false;
            this.isLoading = false;
            this.reopenActionPopup();
        }
    }

    async uploadFileInChunks(uploadUrl) {
        debugger;
        const fileSize = this.selectedFile.size;
        let start = 0;
        let end = this.CHUNK_SIZE;
        let chunkNumber = 1;
        let lastResponseBody;
        while (start < fileSize) {
            const chunk = this.selectedFile.slice(start, end);
            this.uploadMessage = `Uploading chunk ${chunkNumber} (${start}-${end})...`;
            const base64Chunk = await this.readChunkAsBase64(chunk);
            const responseBody = await uploadChunk({ uploadUrl: uploadUrl, base64Chunk: base64Chunk, startByte: start, endByte: Math.min(end, fileSize), totalSize: fileSize });
            lastResponseBody = responseBody;
            start = end;
            end = Math.min(end + this.CHUNK_SIZE, fileSize);
            chunkNumber++;
        }
        const finalMetadata = JSON.parse(lastResponseBody);
        const itemId = finalMetadata.id;
        let fName = this.selectedFile.name
        if(fName.length>=80){
            fName = fName.substring(0,80);
        }
        const subDocId = await createSubDocumentWithPublicLink({ itemId: itemId, parentDocumentId: this.selectedDocumentId, fileName: fName });
        this.showToast('Success', this.selectedFile.name + 'File Uploaded Successfully', 'Success');
        this.handleCancel();
        
        this.loadVisitMap();
    }

    readChunkAsBase64(chunk) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => {
                const base64 = reader.result.split(',')[1];
                resolve(base64);
            };
            reader.onerror = reject;
            reader.readAsDataURL(chunk);
        });
    }

    handleFeedbackChange(event) {
        debugger;
        this.visitFeedback = event.target.value;
    }

    handleCancel() {
        debugger;
        this.visitButtons.visitFeedBack = false;
        this.visitButtons.uploadPictures = false;
        this.visitSvreen = true;
        this.reopenActionPopup();
        this.selectedFile = null;

        const fileInput = this.template.querySelector('[data-id="file-input"]');
        if (fileInput) {
            fileInput.value = null;
        }
    }

    visitUpdateFeedBack() {
        debugger;
        updateVisitFeedback({ visitId: this.selectedVisitId.Id, feedback: this.visitFeedback })
            .then(() => {

                this.visitFeedback = '';
                this.showToast('Success', 'Visit Feedback updated successfully', 'success');
                this.handleCancel();
                this.reopenActionPopup();
            })
            .catch(error => {
                this.showToast('Error', error.body ? error.body.message : error.message, 'error');

            });
    }

    getDefaultFieldValues(name) {
        debugger;
        console.log('name==>' + name);
        const fields = {};
        if (name == 'callLog') {
            fields[SUBJECT_FIELD.fieldApiName] = 'Call'; // You can customize this
            fields[STATUS_FIELD.fieldApiName] = 'Completed';
            fields[SUB_STATUS_FIELD.fieldApiName] = 'Call';
        } else {
            fields[SUBJECT_FIELD.fieldApiName] = ''; // You can customize this
            fields[STATUS_FIELD.fieldApiName] = 'Open';
            fields[SUB_STATUS_FIELD.fieldApiName] = 'Task';
        }
        fields[WHATID_FIELD.fieldApiName] = this.selectedVisitId.Id;   //SUB_STATUS_FIELD
        // Salesforce requires this encoding
        return encodeDefaultFieldValues(fields);
    }

    handleSelect(event) {
        debugger;
        this.selectedTab = event.target.dataset.name;
        this.updateTabClasses();
    }
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }
    updateTabClasses() {
        debugger;
        this.tabs = this.tabs.map(tab => {
            return {
                ...tab,
                class: tab.label === this.selectedTab
                    ? 'slds-tabs_default__item slds-is-active'
                    : 'slds-tabs_default__item'
            };
        });
        switch (this.selectedTab) {
            case 'Emails':
                this.showEmails = true;
                this.showActivities = false;
                this.showPastVisits = false;
                this.showDocs = false;
                this.showOpps = false;
                this.showInvoices = false;
                this.showTickets = false;
                this.showSample = false;
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) pagination.setPagination(5);
                });
                break;
            case 'Activities':
                this.showActivities = true;
                this.showEmails = false;
                this.showPastVisits = false;
                this.showDocs = false;
                this.showOpps = false;
                this.showInvoices = false;
                this.showTickets = false;
                this.showSample = false;
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) pagination.setPagination(5);
                });
                break;
            case 'Past Visits':
                this.showPastVisits = true;
                this.showEmails = false;
                this.showActivities = false;
                this.showDocs = false;
                this.showOpps = false;
                this.showInvoices = false;
                this.showTickets = false;
                this.showSample = false;
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) pagination.setPagination(5);
                });
                break;
            case 'Documents':
                this.showDocs = true;
                this.showEmails = false;
                this.showActivities = false;
                this.showPastVisits = false;
                this.showOpps = false;
                this.showInvoices = false;
                this.showTickets = false;
                this.showSample = false;
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) pagination.setPagination(5);
                });
                break;
            case 'Sample':
                this.showSample = true;
                this.showEmails = false;
                this.showActivities = false;
                this.showPastVisits = false;
                this.showDocs = false;
                this.showOpps = false;
                this.showInvoices = false;
                this.showTickets = false;
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) pagination.setPagination(5);
                });
                break;
            case 'Opportunity':
                this.showOpps = true;
                this.showActivities = false;
                this.showEmails = false;
                this.showPastVisits = false;
                this.showDocs = false;
                this.showSample = false;
                this.showInvoices = false;
                this.showTickets = false;
                setTimeout(() => {
                    const pagination = this.template.querySelector('c-custom-pagination-comp');
                    if (pagination) pagination.setPagination(5);
                });
                break;
                break;
            case 'Invoices':
                this.showInvoices = true;
                this.showEmails = false;
                this.showActivities = false;
                this.showPastVisits = false;
                this.showDocs = false;
                this.showOpps = false;
                this.showTickets = false;
                break;
            case 'Tickets':
                this.showTickets = true;
                this.showEmails = false;
                this.showActivities = false;
                this.showPastVisits = false;
                this.showDocs = false;
                this.showOpps = true;
                this.showInvoices = false;
                break;

            default:
                this.showEmails = true;
                this.showActivities = false;
                this.showPastVisits = false;
                this.showDocs = false;
                this.showOpps = false;
                this.showInvoices = false;
                this.showTickets = false;
                this.showSample = false;
        }
    }

    handleEmailPageChange(event) {
        debugger;
        this.paginatedEmails = event.detail.recordToDisplay;
    }

    handleDocPageChange(event) {
        debugger;
        this.paginatedDocs = event.detail.recordToDisplay;
    }

    handleTaskPageChange(event) {
        debugger;
        this.paginatedTasks = event.detail.recordToDisplay;
    }

    handleRelVisitsPageChange(event) {
        debugger;
        this.paginatedRelVisits = event.detail.recordToDisplay;
    }

    handleSamplePageChange(event) {
        this.paginatedSamples = event.detail.recordToDisplay;
    }

    handleOpportunityPageChange(event) {
        this.paginatedOpportunities = event.detail.recordToDisplay;
    }

    refreshVisitData() {
        debugger;
        this.getVisits();
        this.visitRecord = this.todayVisits.find(visit => visit.Check_In_Time__c && !visit.Check_Out_Time__c);
        if(this.visitRecord){
            this.updateTabClasses();
            this.mainScreen = false;
            this.visitSvreen = true;
        }
    }

    // handleVisit(event) {
    //     debugger;
    //     const id = event.target.id;
    //     this.visitRecord = this.todayVisits.find(visit => id.includes(visit.Id));
    //     this.formatTabsData();
    //     this.visitRecord = { ...this.visitRecord, disableCheckIn: !!this.visitRecord.Check_In_Time__c, disableCheckOut: !!this.visitRecord.Check_Out_Time__c || !this.visitRecord.Check_In_Time__c };
    //     this.mainScreen = false;
    //     this.visitSvreen = true;
    //     this.updateTabClasses();
    //     const newEvent = {
    //         target: {
    //             id: this.visitRecord.Id,
    //             name: 'checkIn'
    //         }
    //     };
    //     this.updateVisit(newEvent);
    // }
    handleVisit(event) {
    debugger;
    const { id, name } = event.target;
    const selectedVisit = this.todayVisits.find(
        visit => id === visit.Id || id.includes(visit.Id)
    );
    if (!selectedVisit) {
        console.error('Selected visit not found');
        return;
    }
    console.log('Action:', name);
    if (name === 'view') {

        this.visitRecord = selectedVisit;

        this.formatTabsData();

        this.visitRecord = {
            ...this.visitRecord,
            disableCheckIn: !!selectedVisit.Check_In_Time__c,
            disableCheckOut:
                !!selectedVisit.Check_Out_Time__c ||
                !selectedVisit.Check_In_Time__c
        };

        this.mainScreen = false;
        this.visitSvreen = true;
        this.showActionPopup = false;
        this.updateTabClasses();

        return;
    }
    const openVisits = this.todayVisits.filter(
        visit =>
            visit.Check_In_Time__c &&
            !visit.Check_Out_Time__c
    );
    console.log('Open Visits:', openVisits);
    console.log('Selected Visit:', selectedVisit.Id);

    const anotherVisitOpen = openVisits.some(
        visit => visit.Id !== selectedVisit.Id
    );

    if (anotherVisitOpen) {
        this.showToast(
            'Error',
            'Kindly Check-Out your previous visit to begin this visit!!',
            'error'
        );
        this.mainScreen = true;
        this.visitSvreen = false;
        return;
    }
    this.visitRecord = selectedVisit;
    this.formatTabsData();
    this.visitRecord = {
        ...this.visitRecord,
        disableCheckIn: !!selectedVisit.Check_In_Time__c,
        disableCheckOut:
            !!selectedVisit.Check_Out_Time__c ||
            !selectedVisit.Check_In_Time__c
    };
    this.mainScreen = false;
    this.visitSvreen = true;
    this.updateTabClasses();
    if (!selectedVisit.Check_In_Time__c) {
        this.updateVisit({
            target: {
                id: selectedVisit.Id,
                name: name || 'checkIn'
            }
        });
    }
    }
    formatTabsData(){
        this.parentId = this.visitRecord.Account__c ? this.visitRecord.Account__c
            : this.visitRecord.Opportunity__c ? this.visitRecord.Opportunity__c
                : this.visitRecord.Sample_Demo__c ? this.visitRecord.Sample_Demo__c
                    : this.visitRecord.Lead__c ? this.visitRecord.Lead__c
                        : this.visitRecord.Project__c ? this.visitRecord.Project__c
                            : this.visitRecord.Case__c ? this.visitRecord.Case__c
                                : this.visitRecord.Id;
        this.emailData = this.visitRecord.Emails ? this.visitRecord.Emails.map((arr, index) => {
            arr.MessageDate = arr.MessageDate ? new Date(arr.MessageDate).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : 'Not Mentioned';
            return {
                ...arr,
                sn: index + 1
            }
        }) : undefined;
        this.activities = this.visitRecord.Tasks ? this.visitRecord.Tasks.map((arr, index) => {
            arr.ActivityDate = arr.ActivityDate ? new Date(arr.ActivityDate).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : 'Not Mentioned';
            return {
                ...arr,
                sn: index + 1
            }
        }) : undefined;
        if(this.selectedTab = 'Activities'){
            setTimeout(() => {
                const pagination = this.template.querySelector('c-custom-pagination-comp');
                if (pagination) pagination.setPagination(5);
            });
        }
        this.relVisits = this.visitRecord.relVisits ? this.visitRecord.relVisits.map((arr, index) => {
            return {
                ...arr,
                visitDate: arr.Visit_Date_Time__c ? new Date(arr.Visit_Date_Time__c).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : '',
                visitTime: arr.Visit_Date_Time__c ? new Date(arr.Visit_Date_Time__c).toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit', hour12: true }) : '',
                sn: index + 1
            }
        }) : undefined;
        const rawSamples = this.visitToSamples ? this.visitToSamples[this.visitRecord.Id] : undefined;
        this.samples = rawSamples ? rawSamples.map((arr, index) => {
            const req = arr.Sample_Required_Date__c ? new Date(arr.Sample_Required_Date__c).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : '';
            const disp = arr.Sample_Dispatch_Date__c ? new Date(arr.Sample_Dispatch_Date__c).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : '';
            return { ...arr, sn: index + 1, Sample_Required_Date__c: req, Sample_Dispatch_Date__c: disp };
        }) : undefined;

        const rawOpps = this.visitToOpportunities ? this.visitToOpportunities[this.visitRecord.Id] : undefined;
        this.opportunities = rawOpps ? rawOpps.map((o, index) => {
            const acctName = o.Account && o.Account.Name ? o.Account.Name : '—';
            return {
                ...o,
                sn: index + 1,
                AccountName: acctName
            };
        }) : undefined;
        this.docs = this.visitRecord.docs ? this.visitRecord.docs.map((arr, index) => {
            arr.CreatedDate = arr.CreatedDate ? new Date(arr.CreatedDate).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : 'Not Mentioned';
            return {
                ...arr,
                sn: index + 1,
                url: arr.Id ? `/sfc/servlet.shepherd/version/renditionDownload?rendition=THUMB720BY480&versionId=${arr.Id}&operationContext=CHATTER&contentId=${arr.ContentDocumentId}` : '',
            }
        }) : undefined;
        console.log('visitRecord ===> ' + JSON.stringify(this.visitRecord));
    }
    handleDocPreview(event) {
        const docId = event.target.dataset.id;
        this.url = this.docs.find(doc => doc.Id === docId).File_Url__c;
        console.log('this.url ===> ' + this.url);
        window.open(this.url, "_blank");
        //this.docPreview = true;
    }

    hidePreview() {
        this.docPreview = false;
    }

    handleBack() {
        this.onLoadVisitData = false;
        this.mainScreen = true;
        this.visitSvreen = false;
    }
    @track showSamplePopup = false;
    @track selectedJourneyId = '';
    openSamplePopup() {
        debugger;
        this.selectedJourneyId = this.visitRecord.Lead__c ? this.visitRecord.Lead__c : this.visitRecord.Opportunity__c ? this.visitRecord.Opportunity__c : this.visitRecord.Account__c ? this.visitRecord.Account__c : '';
        this.showSamplePopup = true;
    }
    confirmOppCreation() {
        this[NavigationMixin.Navigate]({
            type: 'standard__webPage',
            attributes: {
                // url: `/apex/convertJourneyVFPage?id=${this.selectedVisitId.Lead__c}`
                url: `/apex/convertJourneyVFPage?id=${this.selectedVisitId.Lead__c}&visitId=${this.selectedVisitId.Id}`
            }
        }, true);
         this.reopenActionPopup();
    }
    closeSamplePopup() {
        this.showSamplePopup = false;
        this.reopenActionPopup();
    }
    closeConfirmation() {
        this.showOppCreationConfirmation = false;
         this.reopenActionPopup();
    }
    handleSampleClose(event) {
        if (event.detail?.status === 'success') {
            this.closeSamplePopup();       
            this.refreshVisitData();
            
        }
    }
    //chenchulakshmi
    @track showProjectSiteStatusPopup=false;
    updateProjSiteStatus(){
        this.showProjectSiteStatusPopup=true;
    }
    handleProjStUpdError(){
        this.showProjectSiteStatusPopup=false;
        this.showToast('Error', 'Siste Status Update Failed.', 'error');
    }
    handleProjStUpdSuccess() {
        this.showProjectSiteStatusPopup = false;
        this.reopenActionPopup();
        this.refreshVisitData();
        this.showToast('Success', 'Siste Status Updated Successfully.', 'success');
    }
    handleSiteStatusSave() {
        const form = this.template.querySelector('.projEditForm');
        if (form) {
            form.submit();  
        }
    }
    handleSiteStatusCancel() {
        this.showProjectSiteStatusPopup = false;
    }
    @api 
    get isSiteReady() {
        return this.visitRecord?.Project__r?.Site_Status__c == 'Ready';
    }

    handleRefreshClick(event) {
        const icon = event.currentTarget;
        icon.classList.add('spin-once');

        // remove the spin class after animation completes
        setTimeout(() => {
            icon.classList.remove('spin-once');
        }, 800);

        // call your existing refresh logic
        this.getVisits();
    }
    closeNewOppPopup(){
        this.showNewOpportunityScreen = false;
        this.reopenActionPopup(); 
    }
}