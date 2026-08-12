import { LightningElement, track, wire, api } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import saveFeedback from '@salesforce/apex/DmsPortal_Controller.saveFeedback';
import getFeedbackOnLoadData from '@salesforce/apex/DmsPortal_Controller.getFeedbackOnLoadData';

export default class DmsPortalFeedbacks extends LightningElement {
    @api loggedAccount;
    @track feedbackList = [];
    @track paginatedData = [];
    @track showForm = false;
    @track isSubmitDisabled = true;
    @track isLoading = false;
    @track newFeedback = {};
    @track wiredFeedbackList;

    @wire(getFeedbackOnLoadData, {accId: '$loggedAccount.Id'})
    wiredResult(result){
        this.isLoading = true;
        debugger;
        this.wiredFeedbackList = result;
        if(result.data){
            this.feedbackCategories = Object.entries(result.data.feedbackCategories).map(([key, value]) => ({ key, value }));
            this.feedbackList = result.data.feedbacks.map((item, index) => {
                return {
                    'index': index + 1,
                    'id': item.Id,
                    'category': item.Feedback_Category__c,
                    'comment': item.Comments__c,
                    'suggestion': item.Suggestion_for_Improvement__c
                }
            });
            this.isLoading = false;
        } else if(result.error){
            console.log('Error while retrieving feedbacks ===> ' + JSON.stringify(result.error));
            this.isLoading = false;
        }
    }
    get hasData() {
    return this.feedbackList.length > 0;
 }

    handleAddFeedback() {
        this.showForm = true;
    }

    handleCloseModal() {
        this.showForm = false;
        this.suggestion = '';
        this.isSubmitDisabled = true;
    }

    handleChange(event) {
        const field = event.target.dataset.id;
        this.newFeedback[field] = event.target.value;
        this.updateSubmitState();
    }

    updateSubmitState() {
        if(this.newFeedback.Feedback_Category__c && this.newFeedback.Comments__c && this.newFeedback.Suggestion_for_Improvement__c && this.newFeedback.Feedback_Category__c != '' && this.newFeedback.Comments__c != '' && this.newFeedback.Suggestion_for_Improvement__c != '') {
            this.isSubmitDisabled = false;
        } else {
            this.isSubmitDisabled = true;
        }
    }

    handleSubmit() {
        this.isLoading = true;
        saveFeedback({feedback: this.newFeedback, accId: this.loggedAccount.Id})
        .then((result) => {
            result == 'Success' ? refreshApex(this.wiredFeedbackList) : console.log('Error ===> ' + result);
            this.newFeedback = {};
            this.isLoading = false;
        })
        .catch((error) => {
            console.log('Error while saving feedback ===> ' + JSON.stringify(error));
            this.isLoading = false;
        })
        this.handleCloseModal();
    }

    handlePagination(event) {
        this.paginatedData = event.detail.recordToDisplay;
    }
}