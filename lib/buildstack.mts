#!/usr/bin/env node
import * as cdk from 'aws-cdk-lib/core';
import {StatsSiteStack} from './cdk-site-stack.mts';

const app = new cdk.App();
new StatsSiteStack(app, 'StatsSiteStack', {
    env: { account: process.env.CDK_DEFAULT_ACCOUNT, region: process.env.CDK_DEFAULT_REGION },
    description: "extstats,drfriendless.com, test and live"

    /* For more information, see https://docs.aws.amazon.com/cdk/latest/guide/environments.html */
});
app.synth();

