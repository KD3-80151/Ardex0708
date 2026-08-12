import { LightningElement, track } from 'lwc';
import getBlogs  from '@salesforce/apex/DmsPortal_Controller.getBlogs';

export default class DmsPortalBlogSection extends LightningElement {
    @track showDetails = false;
    @track isLoading = false;
    @track selectedBlog = {};
    @track blogs=[];
    @track blogsIdByImageUrl;

    get hasBlogs(){
        return this.blogs && this.blogs.length > 0;
    }

    // blogs = [
    //     {
    //         id: 1,
    //         title: 'Streamlining Inventory with Ardex Endura',
    //         summary: 'Ardex Endura simplifies your inventory management with real-time tracking and easy-to-use dashboards...',
    //         image: '/sfc/servlet.shepherd/version/download/068fs00000005xNAAQ',
    //         date: '4 Nov 2024',
    //         intro: 'Ardex Endura simplifies your inventory management with real-time tracking and easy-to-use dashboards.',
    //         reason: 'Inventory management is the backbone of any dealership. Mismanaged inventory can lead to:',
    //         points: [
    //             'Overstocking, which ties up capital in unsold products.',
    //             'Stockouts, resulting in missed sales opportunities and dissatisfied customers.',
    //             'Inefficient use of storage space and higher operational costs.'
    //         ],
    //         solution: 'Ardex Endura solves these problems by offering real-time inventory tracking, analytics, and automation.',
    //         features: 'Track orders, manage stock, generate reports, and more using Ardex Endura\'s smart dashboard.'
    //     },
    //     {
    //         id: 2,
    //         title: 'Maximize Savings with Schemes and Discounts',
    //         summary: 'Learn how Ardex Endura’s schemes and discount tools empower dealers to optimize costs while boosting sales...',
    //         image: '/sfc/servlet.shepherd/version/download/068fs00000005yzAAA', 
    //     },
    //     {
    //         id: 3,
    //         title: 'Revolutionize Returns with Smart Processes',
    //         summary: 'Handle returns like a pro with Ardex Endura’s efficient return workflows. Minimize delays and track return statuses...',
    //         image: '/sfc/servlet.shepherd/version/download/068fs000000060bAAA'
    //     },
    //     {
    //         id: 4,
    //         title: 'Leverage Dealer Credit Lines for Growth',
    //         summary: 'Ardex Endura offers tailored credit line solutions to help you expand your business. Learn how to unlock working capital...',
    //         image: '/sfc/servlet.shepherd/version/download/068fs000000062DAAQ'
    //     }
    // ];

    connectedCallback(){
        debugger;
        this.isLoading = true;
        getBlogs()
        .then(data => {
            this.blogs = data.listOfBlogs.map(blog=>{
                return {
                    ...blog,
                    subDescription: blog.Description__c.length < 123?blog.Description__c+'....':blog.Description__c.substring(0,123)+'....',
                   // styledDescription:blog.Description__c.replaceAll('<p>','<p style="color:red">'),
                    //  styledDescription : blog.Description__c.replaceAll(/<p>|<h1>|<ul>|<ol>/g, (match) => {if (match === '<p>') return '<p style="color:red;">';
                    //                                                                             if (match === '<h1>') return '<h1 style="color:blue; font-size:24px;">';
                    //                                                                             if(match ==='<ul>') return '<ul style="list-style-position: outside; font-size:18px;">'
                    //                                                                             if(match=== '<ol>') return '<ol style="list-style-position: outside; font-size:18px;">'
                    //                                                                             return match;
                    // }),
                    blogImage: data.blogIdByImageUrl[blog.Id]?.[0],
                    date:new Date(blog.CreatedDate).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' }).replace(',', '')
                }                              
            });
            // this.blogsIdByImageUrl = data.blogIdByImageUrl;
            // console.log('blogs ---> ' + this.blogs);
            // console.log('blogsimagesURL=====>'+this.blogsIdByImageUrl);
            this.isLoading = false;
        }).catch(error => {
            console.log('Error ---> ' + error);
            this.isLoading = false;
        })
    }
    handleReadMore(event) {
        debugger;
        const blogId = event.currentTarget.dataset.id;
        this.selectedBlog = this.blogs.find(blog => blog.Id === blogId);
        this.showDetails = true;
    }

    handleBack() {
        this.showDetails = false;
    }
}